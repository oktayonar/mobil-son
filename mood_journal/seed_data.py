"""
Firebase Firestore Seed Script
Generates realistic journal entries and notifications for
dogukangulumsek01@gmail.com between May 10-18, 2026.

Uses Firebase REST API (no Admin SDK required).
"""

import json
import urllib.request
import urllib.error
import datetime
import random
import sys

# ── Firebase Configuration ──
API_KEY = "AIzaSyAffQ7432ud3tkHiBuXaNg3ReG3SNOedgc"
PROJECT_ID = "mood-journal-51232"
FIRESTORE_BASE = f"https://firestore.googleapis.com/v1/projects/{PROJECT_ID}/databases/(default)/documents"
AUTH_URL = f"https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key={API_KEY}"
LOOKUP_URL = f"https://identitytoolkit.googleapis.com/v1/accounts:lookup?key={API_KEY}"

TARGET_EMAIL = "dogukangulumsek01@gmail.com"


# ── Realistic Turkish Data ──
TRIGGERS = [
    "Sabah erken uyanmak zorunda kaldım, uykusuzluk hissediyorum",
    "İş yerinde toplantıda sunum yaptım",
    "Arkadaşlarla buluşma iptal oldu",
    "Güzel bir yürüyüş yaptım, hava çok güzeldi",
    "Sınav stresi çok yoğun",
    "Aile ile güzel bir akşam yemeği yedik",
    "Trafikte çok bekledim, sinirlerim bozuldu",
    "Yeni bir kitap okumaya başladım",
    "Spor yaptım, kendimi enerjik hissediyorum",
]

NOTES_POOL = [
    "Bugün genel olarak sakin bir gündü.",
    "Biraz stresli bir gündü ama akşama doğru rahatlayabildim.",
    "Kendimi enerjik ve motivasyonlu hissettim.",
    "Biraz yorgun hissediyorum, dinlenmem gerekiyor.",
    "Güzel bir gündü, küçük mutluluklara odaklandım.",
    "Biraz kaygılı hissettim ama meditasyon yardımcı oldu.",
    "Arkadaşlarla vakit geçirmek iyi geldi.",
    "İş yoğunluğu biraz bunaltıcıydı.",
    "Kendime vakit ayırdım, sakinleştirici bir gündü.",
]

COPING_STRATEGIES = [
    "Derin Nefes Alma",
    "Yürüyüş Yapma",
    "Müzik Dinleme",
    "Meditasyon / Yoga",
    "Sevdiğini Ara",
    "Günlük Yazma",
    "Fiziksel Egzersiz",
    "Rahatlatıcı Aktivite",
    "Grounding Tekniği",
]


def firebase_sign_in_anonymous():
    """Try to look up user by email using sign-in (requires knowing password)."""
    # We'll use a different approach - use Firestore to find the user
    pass


def get_id_token_from_custom_approach():
    """
    Since we can't sign in without the password, we'll use the
    Firestore REST API with a different auth approach.
    For a seeding script, we'll try signing in - the user needs to provide password,
    OR we use the Firebase Auth REST API to look up user by email.
    """
    pass


def firestore_request(url, method="GET", data=None, id_token=None):
    """Make a request to Firebase REST API."""
    headers = {"Content-Type": "application/json"}
    if id_token:
        headers["Authorization"] = f"Bearer {id_token}"

    body = json.dumps(data).encode("utf-8") if data else None
    req = urllib.request.Request(url, data=body, headers=headers, method=method)

    try:
        with urllib.request.urlopen(req) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        error_body = e.read().decode("utf-8")
        print(f"HTTP Error {e.code}: {error_body}")
        raise


def sign_in_with_email(email, password):
    """Sign in with email/password and return id_token + uid."""
    data = {
        "email": email,
        "password": password,
        "returnSecureToken": True,
    }
    body = json.dumps(data).encode("utf-8")
    req = urllib.request.Request(
        AUTH_URL,
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )

    try:
        with urllib.request.urlopen(req) as response:
            result = json.loads(response.read().decode("utf-8"))
            return result["idToken"], result["localId"]
    except urllib.error.HTTPError as e:
        error_body = e.read().decode("utf-8")
        print(f"Giriş hatası: {error_body}")
        raise


def to_firestore_timestamp(dt):
    """Convert datetime to Firestore timestamp format."""
    return dt.strftime("%Y-%m-%dT%H:%M:%S.000Z")


def to_firestore_value(value):
    """Convert a Python value to Firestore REST API value format."""
    if value is None:
        return {"nullValue": None}
    elif isinstance(value, bool):
        return {"booleanValue": value}
    elif isinstance(value, int):
        return {"integerValue": str(value)}
    elif isinstance(value, float):
        return {"doubleValue": value}
    elif isinstance(value, str):
        return {"stringValue": value}
    elif isinstance(value, datetime.datetime):
        return {"timestampValue": to_firestore_timestamp(value)}
    else:
        return {"stringValue": str(value)}


def create_journal_entry_doc(user_id, date, mood_score, trigger, notes, coping_strategy):
    """Create a Firestore document for a journal entry."""
    created_at = date + datetime.timedelta(minutes=random.randint(0, 5))
    fields = {
        "user_id": to_firestore_value(user_id),
        "date": to_firestore_value(date),
        "mood_score": to_firestore_value(mood_score),
        "trigger_text": to_firestore_value(trigger),
        "notes": to_firestore_value(notes),
        "coping_strategy": to_firestore_value(coping_strategy),
        "created_at": to_firestore_value(created_at),
    }
    return {"fields": fields}


def create_notification_doc(user_id, title, body, scheduled_for, is_read, related_score):
    """Create a Firestore document for a notification."""
    created_at = scheduled_for - datetime.timedelta(minutes=random.randint(1, 30))
    fields = {
        "user_id": to_firestore_value(user_id),
        "title": to_firestore_value(title),
        "body": to_firestore_value(body),
        "created_at": to_firestore_value(created_at),
        "scheduled_for": to_firestore_value(scheduled_for),
        "is_read": to_firestore_value(is_read),
        "related_score": to_firestore_value(related_score),
    }
    return {"fields": fields}


def generate_entries_data(user_id):
    """Generate 9 days of realistic journal entries (May 10-18)."""
    entries = []

    # Pre-defined realistic data for each day
    day_data = [
        {  # May 10 (Pazar)
            "date": datetime.datetime(2026, 5, 10, 9, 30, 0),
            "mood_score": 6,
            "trigger": "Hafta sonu olmasına rağmen erken uyandım, biraz yorgunum",
            "notes": "Kahvaltıdan sonra biraz daha iyi hissettim. Güneşli bir gün, yürüyüşe çıkmayı planlıyorum.",
            "coping": "Yürüyüş Yapma",
        },
        {  # May 11 (Pazartesi)
            "date": datetime.datetime(2026, 5, 11, 14, 15, 0),
            "mood_score": 4,
            "trigger": "Pazartesi sendromu, iş yerinde yoğun bir gün",
            "notes": "Sabah toplantısı çok uzun sürdü. Öğle molasında biraz nefes aldım ama yine de stresli hissediyorum.",
            "coping": "Derin Nefes Alma",
        },
        {  # May 12 (Salı)
            "date": datetime.datetime(2026, 5, 12, 18, 45, 0),
            "mood_score": 7,
            "trigger": "Projede önemli bir aşamayı tamamladım",
            "notes": "Bugün verimli bir gündü. Projede büyük ilerleme kaydettik. Takım arkadaşlarımla güzel bir iş çıkardık.",
            "coping": "Müzik Dinleme",
        },
        {  # May 13 (Çarşamba)
            "date": datetime.datetime(2026, 5, 13, 20, 0, 0),
            "mood_score": 3,
            "trigger": "Sınav stresi çok yoğun, yeterince çalışamadım",
            "notes": "Kaygı seviyem yüksek. Uyumakta zorlanıyorum. Yarınki sınav için endişeleniyorum.",
            "coping": "Meditasyon / Yoga",
        },
        {  # May 14 (Perşembe)
            "date": datetime.datetime(2026, 5, 14, 16, 30, 0),
            "mood_score": 5,
            "trigger": "Sınav bitti, ama sonuçtan emin değilim",
            "notes": "Sınav beklediğimden daha kolaydı ama yine de bazı sorularda takıldım. Akşam dinlenmem lazım.",
            "coping": "Rahatlatıcı Aktivite",
        },
        {  # May 15 (Cuma)
            "date": datetime.datetime(2026, 5, 15, 19, 0, 0),
            "mood_score": 8,
            "trigger": "Arkadaşlarla buluşma, güzel vakit geçirdik",
            "notes": "Haftanın en güzel günüydü. Arkadaşlarla kafede oturup sohbet ettik. Çok güldük. Kendimi çok iyi hissediyorum.",
            "coping": "Sevdiğini Ara",
        },
        {  # May 16 (Cumartesi)
            "date": datetime.datetime(2026, 5, 16, 11, 0, 0),
            "mood_score": 9,
            "trigger": "Güzel bir yürüyüş ve spor yaptım, hava harika",
            "notes": "Sabah erkenden parkta koştum. Doğayla iç içe olmak çok iyi geldi. Enerjim çok yüksek!",
            "coping": "Fiziksel Egzersiz",
        },
        {  # May 17 (Pazar)
            "date": datetime.datetime(2026, 5, 17, 15, 20, 0),
            "mood_score": 6,
            "trigger": "Aile ile güzel bir öğle yemeği, sonra biraz yorgunluk",
            "notes": "Aileyle güzel zaman geçirdik. Akşama doğru biraz yorgunluk hissettim ama genel olarak iyi bir gündü.",
            "coping": "Günlük Yazma",
        },
        {  # May 18 (Pazartesi)
            "date": datetime.datetime(2026, 5, 18, 12, 45, 0),
            "mood_score": 5,
            "trigger": "Yeni haftaya başlamak biraz ağır geldi",
            "notes": "Hafta sonunun dinlendirici etkisi biraz kayboldu. Ama planlı ve düzenli ilerlemek istiyorum.",
            "coping": "Grounding Tekniği",
        },
    ]

    for dd in day_data:
        entries.append(
            create_journal_entry_doc(
                user_id=user_id,
                date=dd["date"],
                mood_score=dd["mood_score"],
                trigger=dd["trigger"],
                notes=dd["notes"],
                coping_strategy=dd["coping"],
            )
        )

    return entries, day_data


def generate_notifications_data(user_id, day_data_list):
    """Generate notifications that correspond to entries."""
    notifications = []

    for dd in day_data_list:
        score = dd["mood_score"]
        entry_date = dd["date"]

        # 1. Immediate after-form notification (like _showImmediateAfterFormNotification)
        if score <= 3:
            title = "Teşekkürler! 🎉"
            body = "Bugün kendini çok iyi hissetmesen de, duygularını paylaşmak büyük bir adımdı."
        else:
            title = "Teşekkürler! 🎉"
            body = "Bugün nasıl hissettiğini bizimle paylaştığın için teşekkür ederiz. Adım adım ilerliyorsun!"

        notif_time = entry_date + datetime.timedelta(seconds=random.randint(5, 60))
        notifications.append(
            create_notification_doc(
                user_id=user_id,
                title=title,
                body=body,
                scheduled_for=notif_time,
                is_read=True,
                related_score=score,
            )
        )

        # 2. Scheduled reminder notification (like _scheduleNotificationForDate)
        reminder_hour = 20
        reminder_minute = 0
        reminder_time = datetime.datetime(
            entry_date.year, entry_date.month, entry_date.day,
            reminder_hour, reminder_minute, 0
        )

        if score <= 3:
            sched_title = "Bugün nasıl hissediyorsun? 💙"
            sched_body = "Son zamanlarda biraz zorlanmış gibisin. Gel ve içini dök, iyi gelebilir."
        else:
            sched_title = "Harika görünüyorsun! 🌟"
            sched_body = "Kendini iyi hissetmeni görmeyi seviyoruz. Bugün de duygularını kaydetmek ister misin?"

        notifications.append(
            create_notification_doc(
                user_id=user_id,
                title=sched_title,
                body=sched_body,
                scheduled_for=reminder_time,
                is_read=True,
                related_score=score,
            )
        )

    return notifications


def main():
    print("=" * 60)
    print("   MoodJournal - Firebase Veri Seed Script")
    print("=" * 60)
    print()
    print(f"Hedef e-posta: {TARGET_EMAIL}")
    print(f"Tarih araligi: 10 Mayis - 18 Mayis 2026")
    print()

    # Kullanıcı şifresini iste (Direkt veriyoruz)
    password = "dogukanbaba123"

    # Firebase'e giriş yap
    print("\n[INFO] Firebase'e giris yapiliyor...")
    try:
        id_token, uid = sign_in_with_email(TARGET_EMAIL, password)
        print(f"[OK] Giris basarili! UID: {uid}")
    except Exception as e:
        print(f"[ERROR] Giris basarisiz: {e}")
        sys.exit(1)

    # Veri oluştur
    print("\n[INFO] Journal entry verileri olusturuluyor...")
    entries, day_data = generate_entries_data(uid)
    print(f"   {len(entries)} adet journal entry olusturuldu")

    print("\n[INFO] Bildirim verileri olusturuluyor...")
    notifications = generate_notifications_data(uid, day_data)
    print(f"   {len(notifications)} adet bildirim olusturuldu")

    # Firestore'a yaz
    print("\n[INFO] Firestore'a yaziliyor...")
    
    entries_url = f"{FIRESTORE_BASE}/users/{uid}/journal_entries"
    success_entries = 0
    for i, entry in enumerate(entries):
        try:
            firestore_request(entries_url, method="POST", data=entry, id_token=id_token)
            date_str = day_data[i]["date"].strftime("%d Mayis")
            mood = day_data[i]["mood_score"]
            print(f"   [OK] Entry {i+1}/9: {date_str} (Mood: {mood}/10)")
            success_entries += 1
        except Exception as e:
            print(f"   [ERROR] Entry {i+1}/9 yazilamadi: {e}")

    notif_url = f"{FIRESTORE_BASE}/users/{uid}/notifications"
    success_notifs = 0
    for i, notif in enumerate(notifications):
        try:
            firestore_request(notif_url, method="POST", data=notif, id_token=id_token)
            print(f"   [OK] Bildirim {i+1}/{len(notifications)}")
            success_notifs += 1
        except Exception as e:
            print(f"   [ERROR] Bildirim {i+1}/{len(notifications)} yazilamadi: {e}")

    # Sonuç özeti
    print("\n" + "=" * 60)
    print("   SONUC OZETI")
    print("=" * 60)
    print(f"   Journal Entries: {success_entries}/9 basarili")
    print(f"   Bildirimler:     {success_notifs}/{len(notifications)} basarili")
    print()

    if success_entries == 9 and success_notifs == len(notifications):
        print("[SUCCESS] Tum veriler basariyla Firebase'e yazildi!")
    else:
        print("[WARNING] Bazi veriler yazilamadi. Yukaridaki hatalari kontrol edin.")

    print()
    print("Olusturulan journal entry ozeti:")
    print("-" * 50)
    for dd in day_data:
        days_tr = ["Pazartesi", "Sali", "Carsamba", "Persembe", "Cuma", "Cumartesi", "Pazar"]
        day_name = days_tr[dd["date"].weekday()]
        print(f"  {dd['date'].strftime('%d Mayis')} ({day_name}): "
              f"Mood {dd['mood_score']}/10 | "
              f"Strateji: {dd['coping']}")


if __name__ == "__main__":
    main()
