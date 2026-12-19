# FE-06 Evidence Log — Real-Phone Closed-App FCM Safety Alerts

> **Status:** `AWAITING PHYSICAL ANDROID / iOS DEVICE RUN WITH FIREBASE_ENABLED=true`
> Do NOT mark verified until executed on a real phone with the caregiver app force-closed / backgrounded.

## Test Protocol
1. Start backend with `FIREBASE_ENABLED=true` and valid `GOOGLE_APPLICATION_CREDENTIALS`.
2. Log in as **Youssef** (`youssef.demo@amansenior.ma`) on a physical Android/iOS device and verify `POST /api/v1/devices` registers the FCM token.
3. Force-close / swipe away the Aman Senior app on the caregiver's phone.
4. Trigger **SOS Urgent** as **Hajj Ahmed** (`+212600000001` / `1234`) OR advance clock `+35 min` via `/api/v1/dev/clock/advance`.
5. Record delivery latency, push title/body (confirm **zero medication names** per `RG-5`), and WhatsApp/SMS/Email fallback arrival.

| Device / OS | App State | Trigger | FCM Latency | Fallback Received | RG-5 Safe Payload | Result |
|---|---|---|---|---|---|---|
| _TBD_ | _Force-closed_ | _SOS_URGENT_ | _TBD_ | _TBD_ | _TBD_ | `PENDING` |
| _TBD_ | _Background_ | _ABSENCE_LVL1_ | _TBD_ | _TBD_ | _TBD_ | `PENDING` |
