# How to run Run Locally

## Prerequisites
- Flutter SDK installed
- Firebase project setup
- FlutterFire CLI installed
- Code editor (e.g., VSCode)

## Steps to Run the Flutter Application Locally

### 1. Clone the Repository
```bash
git clone <repository_url>
cd <repository_name>
```

### 2. Install Dependencies
```bash
flutter pub get
```

### 3. Configure Firebase
- Run the FlutterFire CLI to configure Firebase:
```bash
flutterfire configure
```
- Follow the prompts to select your Firebase project and platforms.

### 4. Run the Application
```bash
flutter run
```

## Firebase emulator suite (local prototype testing, #87 slice)

Ports are configured in `firebase.json` (`emulators` section):

| Service | Port |
|---|---|
| Auth | 9099 |
| Firestore | 8080 |
| Realtime Database | 9000 |
| Hosting | 5000 |
| Storage | 9199 |
| Emulator UI | 4000 |

```bash
cp .env.example .env   # then fill in your local values (never commit .env)
firebase emulators:start   # requires firebase-tools (global CLI)
```

Rules/indexes are versioned in-repo (`firestore.rules`,
`firestore.indexes.json`, `storage.rules`) and load into the local
suite, which makes it the right place to prototype rules changes
before any deploy. Emulators start empty (no seed data).

**Load-bearing caveats — `emulators:start` alone does NOT point the
app at the local suite:**

- `FirebaseService._connectToEmulator()` (`lib/service/firebase_service.dart`)
  only runs when `environment == Environment.development`, but the
  registration hard-codes `Environment.production`
  (`lib/locator/service_locator.dart`). Wiring a dev switch is a
  follow-up change; until then the app always talks to the real
  Firebase project, emulators or not.
- That hook hard-codes host `localhost`, which is wrong for the
  Android emulator (`10.0.2.2`) and for physical devices (LAN IP).
- Cloud Functions are not wired to an emulator (`connectToEmulator()`
  in `cloud_functions_service.dart` is never called and `firebase.json`
  has no functions-emulator port); the Python functions need separate
  setup. The book-search callable therefore stays remote-only locally.
- Never use `firebase deploy` as a debugging step for rules behaviour —
  prove it in the emulator UI/rules playground first.

## Using Provider for State Management

### 1. Add Dependencies
Add the following dependencies to your `pubspec.yaml` file:
```yaml
dependencies:
    flutter:
        sdk: flutter
    provider: ^5.0.0
    firebase_core: latest_version
    firebase_auth: latest_version
    cloud_firestore: latest_version
```

### 2. Initialize Firebase
In your `main.dart` file, initialize Firebase:
```dart
void main() async {
    WidgetsFlutterBinding.ensureInitialized();
    await Firebase.initializeApp();
    runApp(MyApp());
}
```

### 3. Create a Provider
Create a provider for managing state, e.g., `auth_provider.dart`:
```dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthProvider with ChangeNotifier {
    final FirebaseAuth _auth = FirebaseAuth.instance;
    User? _user;

    User? get user => _user;

    Future<void> signIn(String email, String password) async {
        try {
            UserCredential userCredential = await _auth.signInWithEmailAndPassword(email: email, password: password);
            _user = userCredential.user;
            notifyListeners();
        } catch (e) {
            print(e);
        }
    }

    Future<void> signOut() async {
        await _auth.signOut();
        _user = null;
        notifyListeners();
    }
}
```

### 4. Provide the Provider
Wrap your app with the `ChangeNotifierProvider` in `main.dart`:
```dart
import 'package:provider/provider.dart';
import 'auth_provider.dart';

void main() async {
    WidgetsFlutterBinding.ensureInitialized();
    await Firebase.initializeApp();
    runApp(
        ChangeNotifierProvider(
            create: (_) => AuthProvider(),
            child: MyApp(),
        ),
    );
}
```

### 5. Consume the Provider
Use the provider in your widgets to manage state:
```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'auth_provider.dart';

class LoginPage extends StatelessWidget {
    @override
    Widget build(BuildContext context) {
        final authProvider = Provider.of<AuthProvider>(context);

        return Scaffold(
            appBar: AppBar(title: Text('Login')),
            body: Center(
                child: Column(
                    children: [
                        TextField(
                            decoration: InputDecoration(labelText: 'Email'),
                            onChanged: (value) {
                                // Handle email input
                            },
                        ),
                        TextField(
                            decoration: InputDecoration(labelText: 'Password'),
                            obscureText: true,
                            onChanged: (value) {
                                // Handle password input
                            },
                        ),
                        ElevatedButton(
                            onPressed: () {
                                authProvider.signIn('email', 'password');
                            },
                            child: Text('Login'),
                        ),
                    ],
                ),
            ),
        );
    }
}
```

This setup will allow you to run your Flutter application locally with Provider state management and Firebase integration.