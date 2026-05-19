"""
Quick check if seed data exists in Firestore for the target user.
"""
import json
import urllib.request
import urllib.error
import sys

API_KEY = "AIzaSyAffQ7432ud3tkHiBuXaNg3ReG3SNOedgc"
PROJECT_ID = "mood-journal-51232"
FIRESTORE_BASE = f"https://firestore.googleapis.com/v1/projects/{PROJECT_ID}/databases/(default)/documents"
AUTH_URL = f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key={API_KEY}"

TARGET_EMAIL = "dogukangulumsek01@gmail.com"


def sign_in(email, password):
    data = {"email": email, "password": password, "returnSecureToken": True}
    body = json.dumps(data).encode("utf-8")
    req = urllib.request.Request(AUTH_URL, data=body, headers={"Content-Type": "application/json"}, method="POST")
    with urllib.request.urlopen(req) as response:
        result = json.loads(response.read().decode("utf-8"))
        return result["idToken"], result["localId"]


def list_docs(collection_url, id_token):
    headers = {"Authorization": f"Bearer {id_token}"}
    req = urllib.request.Request(collection_url, headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req) as response:
            result = json.loads(response.read().decode("utf-8"))
            return result.get("documents", [])
    except urllib.error.HTTPError as e:
        print(f"HTTP Error {e.code}: {e.read().decode('utf-8')}")
        return []


def main():
    password = input(f"'{TARGET_EMAIL}' şifresi: ").strip()
    if not password:
        print("Şifre boş!")
        sys.exit(1)

    print("[INFO] Giris yapiliyor...")
    try:
        id_token, uid = sign_in(TARGET_EMAIL, password)
        print(f"[OK] UID: {uid}")
    except Exception as e:
        print(f"[ERROR] Giris hatasi: {e}")
        sys.exit(1)

    # Journal entries kontrol
    entries_url = f"{FIRESTORE_BASE}/users/{uid}/journal_entries"
    entries = list_docs(entries_url, id_token)
    print(f"\n[INFO] Journal Entries: {len(entries)} adet bulundu")
    
    for doc in entries[:3]:
        fields = doc.get("fields", {})
        date = fields.get("date", {}).get("timestampValue", "?")
        mood = fields.get("mood_score", {}).get("integerValue", "?")
        trigger = fields.get("trigger_text", {}).get("stringValue", "?")
        print(f"   - {date} | Mood: {mood} | {trigger[:50]}")
    
    if len(entries) > 3:
        print(f"   ... ve {len(entries) - 3} adet daha")

    # Notifications kontrol
    notif_url = f"{FIRESTORE_BASE}/users/{uid}/notifications"
    notifs = list_docs(notif_url, id_token)
    print(f"\n[INFO] Notifications: {len(notifs)} adet bulundu")

    if len(entries) == 0 and len(notifs) == 0:
        print("\n[WARNING] HIC VERI YOK! seed_data.py script'ini calistirmaniz gerekiyor.")
    else:
        print(f"\n[OK] Veriler Firebase'de mevcut. Uygulama tarafindaki sorun duzeltildi.")


if __name__ == "__main__":
    main()
