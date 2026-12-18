# FCC Admin Android App (Flutter)

Native Android admin application for **Fresh Chicken Center** featuring:
- Always-On Android Foreground Service polling paid orders every 10 seconds (continues ringing even when screen is off or app is swiped closed)
- Continuous looping order alarm (`order_ring.wav`) + vibration until the order is accepted (`preparing`)
- One-tap **Accept Order** (in app banner, order card, order details, or lock-screen notification)
- **Ring ON / OFF** toggle + **Test Ring** + **Silence** controls
- Native Orders, Products & Banners, Delivery Areas (including `Other (Solapur City)`), and Revenue analytics tabs

## Download APK
Once GitHub Actions completes a build on `main`, download `FCC-Admin.apk` from the repository **Releases** page (`/releases/latest/download/FCC-Admin.apk`) or workflow **Artifacts**.
