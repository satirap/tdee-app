# TDEE Widget (macOS) — ต้น

วิดเจ็ตแสดง **แคลวันนี้เทียบเป้า + โปรตีนวันนี้** ของ "ต้น" บนศูนย์การแจ้งเตือน / เดสก์ท็อป macOS
อ่านข้อมูลจาก Firestore ตรง ๆ แบบ **อ่านอย่างเดียว** (ไม่เขียนข้อมูลใด ๆ)

- host app: SwiftUI (หน้าต่างเล็ก โชว์สถานะ + ปุ่มโหลดใหม่ + เวอร์ชัน/วันที่ build)
- widget extension: WidgetKit (ขนาด Small + Medium)
- โหลดเฉพาะ `days` + `log` ของวันนี้ด้วย field mask → payload ~40 KB (ไม่ใช่ทั้งเอกสาร ~2 MB)

## ข้อมูลที่โชว์
| | ที่มา |
|---|---|
| แคลที่กินวันนี้ | `vault/{pin}/people/ton.days[วันนี้].kcal` (ถ้ายังไม่มี คำนวณจาก log ด้วยสูตร `eff()` เดียวกับเว็บ) |
| เป้าแคลวันนี้ | `…days[วันนี้].target` (ถ้ายังไม่มี ใช้ target ล่าสุด) |
| โปรตีนวันนี้ (ก.) | รวมจาก `…log[วันนี้]` ด้วยสูตร `eff()` (ข้ามรายการ `plan`) |

> วงแหวน: เขียว = อยู่ในเป้า, ส้ม = เกินเป้า (รอบที่สอง) — โทนเดียวกับกราฟในแอป (ไม่ใช้สีแดง)

## ตั้งค่า + build

1. ใส่ PIN (ครั้งเดียว):
   ```bash
   cp Local.xcconfig.example Local.xcconfig   # แล้วแก้ TDEE_PIN = <PIN จริง>
   ```
   (ผู้ใช้เครื่องนี้มี `Local.xcconfig` ที่ใส่ PIN ให้แล้ว — gitignored ไม่ขึ้น git)

2. สร้างโปรเจกต์ Xcode:
   ```bash
   brew install xcodegen   # ครั้งเดียว ถ้ายังไม่มี
   ./build.sh
   open TDEEWidget.xcodeproj
   ```

3. ใน Xcode: เลือกทั้งสอง target (`TDEEWidgetHost`, `TDEEWidgetExtension`) →
   แท็บ **Signing & Capabilities** → ตั้ง **Team** ของตัวเอง → กด **Run** ที่ host app หนึ่งครั้ง

4. เพิ่มวิดเจ็ต: คลิกวันที่/เวลามุมขวาบน → เลื่อนลงสุด → **แก้ไขวิดเจ็ต** → ค้นหา **"TDEE ต้น"** → เลือกขนาด

### ถ้าไม่อยากใช้ xcodegen (สร้างด้วยมือ)
File ▸ New ▸ Project ▸ macOS App (`TDEEWidgetHost`) → File ▸ New ▸ Target ▸ **Widget Extension** (`TDEEWidgetExtension`, ไม่ต้องติ๊ก Live Activity) → ลากไฟล์ใน `App/`, `Widget/`, `Shared/` เข้าตามโฟลเดอร์ (Shared อยู่ทั้งสอง target) → เปิด **App Sandbox** + **Outgoing Connections (Client)** ทั้งสอง target → ใส่คีย์ `TDEEPin` / `TDEEPerson` ใน Info.plist ของทั้งสอง target (หรือชี้ base config ไปที่ `Local.xcconfig`)

## เวอร์ชัน
`stamp-widget.sh` เขียน `Shared/BuildInfo.generated.swift` จากไฟล์ `../VERSION` + เวลา build อัตโนมัติ
ทุกครั้งที่ build (pre-build phase) — host app จะโชว์ `vX · build YYYY-MM-DD HH:MM` ที่ด้านล่าง

## ความปลอดภัยข้อมูล
- อ่านอย่างเดียว (REST GET) — ไม่มี `updateDoc`/`setDoc`/`PATCH` ใด ๆ จึงไม่กระทบข้อมูล
- PIN ไม่อยู่ในโค้ดที่ commit (อยู่ใน `Local.xcconfig` ที่ gitignored)
- apiKey/projectId เป็นค่า public ของ Firebase web (เหมือน `firebase-config.js`) — commit ได้
