# Physical Device Alarm Evidence Log (`FE-03` — Section 8.3)

> **Status:** `TEMPLATE — AWAITING PHYSICAL ANDROID / iOS DEVICE RUN`  
> Unit tests in `app/test/features/medications_doses/` verify the pure Dart `Africa/Casablanca` Ramadan slot calculator and the `<= 64` iOS rolling notification cap. Physical hardware measurements below must be filled in before the Week 12 soutenance.

| Device / OEM | OS Version | Exact Alarm Permission | Battery Setting | Airplane Mode? | Scheduled Time (Casablanca) | Actual Fire Time | Drift (`< 30s` SLA) | Notes |
|---|---|---|---|---|---|---|---|---|
| Xiaomi / Redmi | _TBD_ | _TBD_ | _No restrictions_ | Yes | _TBD_ | _TBD_ | _TBD_ | Verify Autostart enabled |
| Samsung Galaxy | _TBD_ | _TBD_ | _Unrestricted_ | Yes | _TBD_ | _TBD_ | _TBD_ | Verify Sleeping Apps exclusion |
| iOS Simulator / iPhone | _TBD_ | Granted | N/A | Yes | _TBD_ | _TBD_ | _TBD_ | Verify pending count `<= 64` |
