"""
Firebase Cloud Functions module for Learnza application.
Handles HTTP requests and Firebase service initialization.
"""

import traceback
from datetime import datetime
import json
import random
import asyncio as _asyncio
from firebase_functions import https_fn, firestore_fn
from firebase_admin import initialize_app, credentials, firestore, auth, storage, messaging

from email_service import EmailService
from model import UserModel as _UserModel, UserRole as _UserRole
from utils import create_random_avatar

cred = credentials.Certificate("serviceAccountKey.json")

app = initialize_app(cred, {"storageBucket": "learnza.firebasestorage.app"})

db = firestore.client()
auth_client = auth
storage_client = storage.bucket()

email_service = EmailService()


@https_fn.on_request()
def on_request_example(_: https_fn.Request) -> https_fn.Response:
    """Handle HTTP requests and return a Hello World response."""
    return https_fn.Response("Hello world!")


@https_fn.on_request()
def create_new_user_by_admin(request: https_fn.Request) -> https_fn.Response:
    """
    Create a new user by admin.

    Accepts a POST request with user details in the request body.
    Only users with admin role can access this function.

    Request body should contain:
    - email: Email address for the new user
    - password: Initial password
    - fullName: User's full name
    - role: User role (admin, teacher, student, bot)
    - Additional fields based on user role

    Returns:
    - Success response with user data
    - Error response with appropriate status code
    """
    # Check request method
    if request.method != "POST":
        return https_fn.Response(
            json.dumps({"message": "Method not allowed"}),
            status=405,
            content_type="application/json",
        )

    try:
        # Parse request body
        request_data = request.get_json()

        if not request_data:
            return https_fn.Response(
                json.dumps({"message": "Invalid request body"}),
                status=400,
                content_type="application/json",
            )

        # Extract required fields
        email = request_data.get("email")
        full_name = request_data.get("fullName")
        role = request_data.get("role")
        password = "".join(
            random.choices(
                "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", k=10
            )
        )
        profile_image_url = request_data.get("profileImageURL")
        phone_number = request_data.get("phoneNumber")

        if profile_image_url is None:
            profile_image_url = create_random_avatar()
        # Validate required fields
        if not all([email, full_name, role]):
            return https_fn.Response(
                json.dumps({"message": "Missing required fields"}),
                status=400,
                content_type="application/json",
            )

        # Validate role
        try:
            role = _UserRole(role)
        except ValueError:
            return https_fn.Response(
                json.dumps(
                    {
                        "message": f"Invalid role. Must be one of: {[r.value for r in _UserRole]}"
                    }
                ),
                status=400,
                content_type="application/json",
            )

        # Create user in Firebase Auth
        user_record = auth.create_user(
            email=email,
            password=password,
            display_name=full_name,
            email_verified=True,
            photo_url=profile_image_url,
            phone_number=phone_number,
        )

        auth.set_custom_user_claims(user_record.uid, {"role": role})

        _asyncio.run(email_service.send_welcome_email(email, full_name, password, role))

        # Prepare user data model
        user_data = {
            "uid": user_record.uid,
            "email": email,
            "fullName": full_name,
            "role": role.value,
            "createdAt": datetime.now().isoformat(),
            "isActive": True,
        }
        user_data["address"] = request_data.get("address")
        user_data["title"] = request_data.get("title")
        user_data["batch"] = request_data.get("batch")
        user_data["motherName"] = request_data.get("motherName")
        user_data["fatherName"] = request_data.get("fatherName")
        user_data["lastseen"] = request_data.get("lastseen")
        user_data["isOnline"] = request_data.get("isOnline", False)
        user_data["blockedUsers"] = request_data.get("blockedUsers", [])
        user_data["contactUsers"] = request_data.get("contactUsers", [])
        user_data["courseId"] = request_data.get("courseId")
        user_data["departmentId"] = request_data.get("departmentId")
        user_data["banReason"] = request_data.get("banReason")
        user_data["profileImageURL"] = profile_image_url

        # Add any additional fields from request
        for key, value in request_data.items():
            if key not in user_data and hasattr(_UserModel, key):
                user_data[key] = value

        # Validate data against model
        user_model = _UserModel(**user_data)

        # Save to Firestore
        db.collection("users").document(user_record.uid).set(
            user_model.model_dump(exclude_unset=True)
        )

        # Set custom claims for role-based auth
        auth_client.set_custom_user_claims(user_record.uid, {"role": role.value})

        # Return success response
        return https_fn.Response(
            json.dumps(
                {
                    "success": True,
                    "message": f"User created successfully with ID: {user_record.uid}",
                    "user": user_model.model_dump(exclude_unset=True),
                }
            ),
            status=201,
            content_type="application/json",
        )

    except Exception as e:  # pylint: disable=broad-exception-caught
        error_details = {"error": str(e), "traceback": traceback.format_exc()}
        print(f"Error creating user: {error_details}")

        return https_fn.Response(
            json.dumps({"error": "Internal server error", "details": str(e)}),
            status=500,
            content_type="application/json",
        )


@firestore_fn.on_document_created(document="messages/{messageId}")
def send_push_notification(
    event: firestore_fn.Event[firestore_fn.DocumentSnapshot],
) -> None:
    """
    Cloud Function triggered when a new message is created.
    Sends FCM push notification to the recipient.
    """
    try:
        message_data = event.data.to_dict()
        if not message_data:
            print("No message data found")
            return

        sender_id = message_data.get("senderId")
        receiver_id = message_data.get("receiverId")
        group_id = message_data.get("groupId")
        content = message_data.get("content", "New message")

        # Get sender info for notification title
        sender_doc = db.collection("users").document(sender_id).get()
        sender_name = "Someone"
        if sender_doc.exists:
            sender_data = sender_doc.to_dict()
            sender_name = sender_data.get("fullName", "Someone")

        # Determine recipients
        recipient_ids = []
        if receiver_id:
            # Private message
            recipient_ids = [receiver_id]
        elif group_id:
            # Group message - get all group members except sender
            group_doc = db.collection("groups").document(group_id).get()
            if group_doc.exists:
                group_data = group_doc.to_dict()
                members = group_data.get("members", [])
                recipient_ids = [m for m in members if m != sender_id]

        if not recipient_ids:
            print("No recipients found")
            return

        # Collect FCM tokens from all recipients
        all_tokens = []
        for recipient_id in recipient_ids:
            user_doc = db.collection("users").document(recipient_id).get()
            if user_doc.exists:
                user_data = user_doc.to_dict()
                tokens = user_data.get("fcmTokens", [])
                all_tokens.extend(tokens)

        if not all_tokens:
            print(f"No FCM tokens found for recipients: {recipient_ids}")
            return

        # Truncate message content for notification
        notification_body = content[:100] + "..." if len(content) > 100 else content

        # Build notification message
        notification = messaging.Notification(
            title=sender_name,
            body=notification_body,
        )

        # Add data payload for navigation
        data = {
            "type": "new_message",
            "senderId": sender_id,
        }
        if receiver_id:
            data["chatRoomId"] = message_data.get("chatRoomId", "")
        if group_id:
            data["groupId"] = group_id

        # Send to all tokens (batch up to 500)
        for i in range(0, len(all_tokens), 500):
            batch_tokens = all_tokens[i : i + 500]
            multicast = messaging.MulticastMessage(
                tokens=batch_tokens,
                notification=notification,
                data=data,
            )
            response = messaging.send_each_for_multicast(multicast)
            print(
                f"Sent {response.success_count}/{len(batch_tokens)} notifications successfully"
            )

            # Clean up invalid tokens
            if response.failure_count > 0:
                for idx, send_response in enumerate(response.responses):
                    if not send_response.success:
                        error = send_response.exception
                        if error and hasattr(error, "code"):
                            if error.code in [
                                "messaging/invalid-registration-token",
                                "messaging/registration-token-not-registered",
                            ]:
                                # Remove invalid token from user's fcmTokens
                                invalid_token = batch_tokens[idx]
                                _remove_invalid_token(recipient_ids, invalid_token)

    except Exception as e:  # pylint: disable=broad-exception-caught
        print(f"Error sending push notification: {e}")
        print(traceback.format_exc())


def _remove_invalid_token(user_ids: list, invalid_token: str) -> None:
    """Remove an invalid FCM token from users' fcmTokens arrays."""
    for user_id in user_ids:
        try:
            db.collection("users").document(user_id).update(
                {"fcmTokens": firestore.ArrayRemove([invalid_token])}
            )
            print(f"Removed invalid token from user {user_id}")
        except Exception as e:  # pylint: disable=broad-exception-caught
            print(f"Failed to remove token from user {user_id}: {e}")

