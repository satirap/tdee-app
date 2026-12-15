# LOGIC — TDEE Tracker (ต้น & พัช)
> อัปเดตล่าสุด: 2026-12-16 · เวอร์ชันแอป: v1.26.1
>
> **ไฟล์นี้คือ "สมองสำรอง" ของโปรเจกต์** — อ่านตรงนี้ก่อนแก้โค้ด จะเข้าใจทันทีโดยไม่ต้องไล่โค้ดใหม่
> แก้ logic/flow/auth/config/deploy เมื่อไหร่ ให้อัปเดตไฟล์นี้ + ลงบรรทัดในหัวข้อ 10 ทุกครั้ง

---

## 1. ภาพรวม (Overview) — 30 วินาทีเข้าใจ
- **ทำอะไร:** แอปติดตามการลดไขมันของ 2 คน (ต้น & พัช) — คำนวณ TDEE/เป้าแคลอรี, บันทึกอาหาร (P/C/F/kcal), ชั่งน้ำหนัก + % ไขมัน, ผลสแกนร่างกาย, และติดตามโปรตีน
- **ใครใช้:** ต้น (เจ้าของ, เขียนไทย) และพัช — ใช้ PIN ร่วมกันเข้าถึงข้อมูลชุดเดียวกัน
- **Stack:** Static web app ไฟล์เดียว (`index.html` ~2.8k บรรทัด: HTML+CSS+ES module) · Firebase Firestore (client เขียนตรง) · Chart.js · Anthropic SDK (เฉพาะฟีเจอร์ AI) · โฮสต์บน **GitHub Pages** (deploy = push `main`) → https://satirap.github.io/tdee-app/

## 2. ไฟล์สำคัญ (Key files)
| ไฟล์ | หน้าที่ |
|---|---|
| `index.html` | ทั้งแอป (HTML + CSS + 1 ES module) |
| `foods-th.js` | `STD_FOODS` อาหารอ้างอิงมาตรฐาน |
| `firebase-config.js` | config Firebase (public) |
| `firestore.rules` | กฎความปลอดภัย Firestore |
| `VERSION` · `CHANGELOG.md` · `stamp.sh` | เวอร์ชัน + ประทับ build date ลง index.html |
| `backups/` | backup Firestore ในเครื่อง (gitignored) |
| `CLAUDE.local.md` | PIN + คำสั่ง backup (ไม่ commit) |
| `macos-widget/` | วิดเจ็ต macOS native (SwiftUI + WidgetKit) — แยกจากเว็บ, อ่าน Firestore อย่างเดียว · PIN อยู่ใน `Local.xcconfig` (gitignored) |

## 3. Flow หลัก (Main flows)
### Flow A: เข้าใช้งาน (PIN)
1. ผู้ใช้กรอก PIN → เก็บใน `localStorage['tdee-pin']` (ไม่เคยอยู่ในโค้ด)
2. ข้อมูลอยู่ที่ `vault/{pin}/…` · PIN ผิด = Firestore ปฏิเสธเอง (permission-denied → ล็อก)
3. `onSnapshot` subscribe เอกสารของ ton/patt/health/shared → sync realtime

### Flow B: บันทึก/แก้ข้อมูล
1. แก้ใน UI → `save()` → เขียนเฉพาะ field ที่เปลี่ยน (`updateDoc` รายฟิลด์ หรือ `setDoc` ทั้งก้อนเมื่อเอกสารยังไม่มี)
2. คิวเขียน (`enqueueWrite`/`pumpWrites`) กันเขียนชนและรองรับ offline
3. วันละครั้ง สำรองข้อมูลทุกคนไว้ที่ `vault/{pin}/backups/{date}` อัตโนมัติ

### Flow C: คำนวณเป้าหมายต่อวัน
1. `calc(p)` → BMR (สูตร หรือค่าจริงจากสแกน Boditrax) × job factor + ออกกำลัง → TDEE → target = TDEE − deficit (มีขั้นต่ำ floor)
2. วันที่มี day type / Apple Health → ใช้ TDEE จริงของวันนั้นแทนค่าเฉลี่ย
3. `macros(p)` → โปรตีน (ดูข้อ 6), ไขมัน % ของแคล, คาร์บ = ส่วนที่เหลือ

## 4. Auth & สิทธิ์
- **ไม่มี login บัญชี** — ใช้ **PIN** เป็นกุญแจเข้าถึง path `vault/{pin}/…`
- PIN เก็บใน `localStorage` เท่านั้น (ไม่อยู่ในโค้ด public) · `firestore.rules` อนุญาตเฉพาะ PIN จริง
- **ค่า PIN จริง + path เอกสาร + คำสั่ง backup อยู่ใน `CLAUDE.local.md`** (ไม่ commit, ห้ามใส่ค่า PIN ในไฟล์ที่ commit)
- Anthropic AI key: ผู้ใช้ใส่เองผ่านปุ่ม "✨ AI key" เก็บในเครื่อง (ใช้เฉพาะฟีเจอร์ AI)

## 5. Data / ฐานข้อมูล (Firestore `vault/{PIN}/…`)
- `people/{ton|patt}`: profile, goals, `activities`, `entries[]` (ชั่งน้ำหนัก + `fat` %), `log{date:[items]}`, `days{date:{kcal,target}}`, `scans{date:{metric}}`, `workouts`, `dayType`, `typeKcal`
- **Log item:** `id, foodId?, name, p,c,f,kcal (ต่อ serving), qty, amount, unit, meal('b'|'l'|'d'), adj?, parts?[]` · ค่าจริงผ่าน `eff(x)`
- `health/{ton|patt}`: `days{date:{active,resting}}` — **เขียนโดย iPhone Shortcut เท่านั้น** แอปแค่อ่าน (วันนี้ = "เท่าที่ทำได้", อดีต = TDEE จริงเต็มวัน)
- `shared/foods`: `foods`, `meals`, `uses`, `hidden`, `cats`
- `backups/{date}`: สำเนาอัตโนมัติรายวัน
- **Boditrax scans** (เฉพาะ ton): `FatFreeMass`(มวลไร้ไขมัน), `FatMass`, `MuscleMass`, `BasalMetabolicRatekJ` ฯลฯ

## 6. Business logic / กฎสำคัญ
- **โปรตีน = ก./กก. ของ "มวลพื้นฐาน"** (`macros()` + `leanMass()`):
  - มีข้อมูล % ไขมัน → ใช้ **มวลไร้ไขมัน** อัตโนมัติ (ไม่นับเนื้อไขมัน) — แหล่ง: สแกน `FatFreeMass` ก่อน, ไม่มีใช้ `น้ำหนัก × (1 − %ไขมัน/100)` จากการชั่งล่าสุด
  - ไม่มีข้อมูลไขมัน → ใช้ **น้ำหนักตัว** (เช่น พัช)
  - override ได้ด้วย field `p.proteinBasis` (`'lean'`/`'weight'`) — หน้า "เป้าหมาย" โชว์ตัวเลือกเฉพาะคนที่มีข้อมูลไขมัน
- **ไขมัน** = % ของแคล (AMDR 20–35%) · **คาร์บ** = ส่วนที่เหลือ
- **ถ้อยคำ:** กินเกิน target แต่ต่ำกว่า TDEE = "ยังลดอยู่", เกิน TDEE = "พักลด" (สีเหลือง ไม่ใช่แดง) · ห้ามใช้คำว่า "เกิน" กับ kcal
- **สีแท่งกราฟแคลอรี:** เขียว = ในเป้า ±tol, ส้ม = ต่ำกว่า, ฟ้า = สูงกว่าแต่ยังลดอยู่, ม่วงอ่อน = เกิน TDEE วันนั้น (เส้น TDEE = ม่วงทึบ)
- `KCAL_PER_KG = 7700` (1 กก.ไขมัน) · `TOL_DEFAULT = 100` · `TYPE_KCAL = {badminton:900, weights:300, rest:0}`
- **Day types / workouts / scans เปิดเฉพาะ ton** (`DAY_TYPE_IDS`, `WORKOUT_IDS`, `SCAN_IDS` = `['ton']`); พัชใช้ค่าเฉลี่ยรายสัปดาห์
- มื้ออาหาร = เช้า/กลางวัน/เย็น เท่านั้น (ข้อมูลเก่า 's'=snack โชว์ใต้ "ไม่ระบุมื้อ")

## 7. Config / การตั้งค่า
- `firebase-config.js` — config public (ปลอดภัยเพราะ rules + PIN คุมจริง)
- `VERSION` — semver แหล่งเดียว · `stamp.sh` ประทับ `APP_VERSION`/`APP_BUILD` ลง index.html (footer โชว์ `v… · build …`)
- CSP ใน `<meta>` หัวไฟล์ — ต่อ gstatic/cdnjs/jsdelivr/openfoodfacts/api.anthropic.com เท่านั้น (เพิ่ม host ใหม่ต้องแก้ CSP)
- `IDS = ['ton','patt']`

## 8. Deploy / รันยังไง
- **deploy = push `main`** → GitHub Pages อัปเดตเอง (~1–2 นาที)
- ทุกครั้ง: ใช้ skill `deploy` → ทำสำเนาทดสอบใน scratchpad `site/` (stub ทุก write), ทดสอบในเบราว์เซอร์, bump VERSION+CHANGELOG, `./stamp.sh`, commit (author `satirap`), push, curl ยืนยันเวอร์ชันสด, backup + compare
- **ทุก deploy / data write ต้อง backup → เทียบ count ก่อน-หลัง** (skill `data-safety`) · เขียนรายฟิลด์เท่านั้น · **ห้ามลบ/ทับข้อมูล**
- Cloud session: ห้ามเขียน Firestore/ห้าม push main — commit+push branch แล้วบอกผู้ใช้ deploy เองจากเครื่อง

## 9. ⚠️ จุดที่ลืมบ่อย / ข้อควรระวัง
- **ห้ามอ่าน index.html ทั้งไฟล์** (ยาว ~2.8k บรรทัด) — grep แล้ว `sed -n` เฉพาะช่วง เพื่อประหยัด token
- `.claude/launch.json` (tracked) ชี้ path scratchpad ของ session เก่า — ทดสอบให้เสิร์ฟ site dir ของ session ปัจจุบันเอง อย่า commit การแก้ path นี้
- `health/*` เขียนโดย Shortcut เท่านั้น — แอปห้ามเขียนทับ
- PIN ผิด = `permission-denied` (terminal) ล็อกทันที — เป็นกลไกความปลอดภัย ไม่ใช่บั๊ก
- เคยมีเหตุ **ข้อมูลหาย 2026-10-08** → จึงมี backup อัตโนมัติ + กฎ back up/verify ก่อนทุก deploy
- แก้โค้ด save/sync/rules/PIN → ผ่าน skill `cloud-data-design` ก่อน

## 10. ประวัติการตัดสินใจ (Decisions)
- `2026-12-16` — **ปิด script sandboxing** (v1.26.1) ใน `project.yml` (`ENABLE_USER_SCRIPT_SANDBOXING=NO`) เพราะ Xcode 27 บล็อก pre-build `stamp-widget.sh` ที่อ่าน `../VERSION`/เขียน `BuildInfo` → build ล้ม "Operation not permitted" · สคริปต์เป็นของเราเอง ปลอดภัย
- `2026-12-16` — **ปุ่มรีเฟรชบนวิดเจ็ต** (v1.26.0) ใช้ AppIntent (`RefreshIntent`) + `Button(intent:)` เรียก `WidgetCenter.reloadAllTimelines()` → ดึง Firestore ใหม่ทันที · วิดเจ็ตแบบโต้ตอบต้อง macOS 14+ · การแก้โค้ดวิดเจ็ตต้อง build/run Xcode ใหม่ทุกครั้งถึงจะมีผล (ต่างจากเว็บที่ push=deploy)
- `2026-12-15` — **เพิ่มวิดเจ็ต macOS native** (v1.25.0) ในโฟลเดอร์ `macos-widget/` (SwiftUI + WidgetKit) โชว์แคล/เป้า/โปรตีนของต้น · เลือก native ตามที่ผู้ใช้ขอ · อ่าน Firestore แบบ **อ่านอย่างเดียว + field mask** (เลี่ยงดึงเอกสาร ~2 MB) · พอร์ตสูตร `eff()` มาใน Swift และยืนยันกับข้อมูลจริงว่าตัวเลขตรง · PIN ไม่ commit (อยู่ `Local.xcconfig` gitignored) · เป้าโปรตีนไม่พอร์ต (ต้องใช้ `macros()`/leanMass ซับซ้อน เสี่ยง slop) จึงโชว์แค่กรัมที่กินวันนี้
- `2026-11-30` — **โปรตีนของต้นคิดจากมวลไร้ไขมันแทนน้ำหนักตัว** (v1.24.0) เพราะต้นมีเครื่องชั่งวัด % ไขมัน และไม่อยากกินโปรตีนเกินจำเป็น (ไม่นับเนื้อไขมัน) · ทำเป็น auto-default ตามการมีข้อมูลไขมัน จึงกระทบเฉพาะต้น ส่วนพัช (มีแต่น้ำหนัก) คงคิดจากน้ำหนักตัว
- `2026-10-18` — สีแท่งกราฟแคลอรี: ฟ้า = เกิน target แต่ยังต่ำกว่า TDEE (ยังลดอยู่), ม่วง = เกิน TDEE
- `2026-10-16` — เพิ่มสีแท่งกราฟตามเป้า/TDEE + ตั้ง DEFAULT_REST_FROM (วันไม่เลือก type = พัก) เฉพาะ trial people
- `2026-10-08` — เหตุข้อมูลหาย → วางระบบ backup อัตโนมัติ + กฎ data-safety (เขียนรายฟิลด์, ห้ามลบ/ทับ)
