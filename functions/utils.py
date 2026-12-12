"""
Utility functions for the application.
"""

import random


def generate_search_keywords(text: str) -> list:
    """
    Generate all unique lowercase substrings from each whitespace part
    of the input text (typically a full name).

    Server precedent: backend/update_firestore_users.py (backfill).
    Per-part substrings keep arrays bounded; accepted consequence:
    multi-word phrase queries don't match (people search lowercases
    the whole query and arrayContains-matches single elements).

    Returns an empty list for empty input.
    """
    if not text:
        return []

    keywords = set()
    lowercase_text = text.lower()

    for part in lowercase_text.split():
        if part:
            for i in range(len(part)):
                for j in range(i + 1, len(part) + 1):
                    keywords.add(part[i:j])

    return sorted(keywords)


def create_random_avatar():
    """
    Generates a random avatar URL using the DiceBear Adventurer API.

    The function selects a random name from a predefined list as a seed and constructs
    a URL that will generate a unique avatar using the DiceBear Adventurer API.

    Returns:
        str: A URL string pointing to a randomly generated SVG avatar with the following parameters:
            - seed: Random name from predefined list
            - scale: 110
            - backgroundColor: transparent
    """
    seed_list = [
        "Jack",
        "George",
        "Kimberly",
        "Katherine",
        "Eliza",
        "Emery",
        "Christian",
        "Jade",
        "Liam",
        "Aiden",
        "Adrian",
        "Christopher",
        "Leah",
        "Easton",
        "Jameson",
        "Jude",
        "Destiny",
        "Kingston",
        "Liliana",
        "Aidan",
    ]
    seed = random.choice(seed_list)
    base_url = "https://api.dicebear.com/9.x/adventurer/svg"
    scale = 110

    url = f"{base_url}?seed={seed}&scale={scale}&backgroundColor=transparent"
    return url
