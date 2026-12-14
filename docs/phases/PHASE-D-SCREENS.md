# Phase D screens: the spec the owner signs off

Every screen in the super-admin portal, in the shape section 8.5 of the design asks for: what it is
for, how you reach it, every state it can be in, its copy in both languages, what belongs to a club
and what belongs to Marmah 90, and what it does when the API says no.

The portal is new in phase D and it is the platform's own surface. There is no club-specific
branding anywhere in it: no club logo in the frame, no club colour, no club name in the navigation.
A club's own identity appears only inside the screen of that club, and only where the platform admin
has to recognise which club they are looking at.

**The frame, once, for every screen below.** The Marmah 90 mark (the 90 tile and the platform name),
the three sections (Clubs, Requests, Totals), a language switch and Sign out. Arabic is the default
and the whole portal flips to right-to-left when it is in Arabic; the switch changes the language of
every string and the direction of every screen at once, and remembers the choice.

---

## 1. Sign in

**Purpose.** Let the platform admin in, and nobody else. **Entry point.** Any address in the portal
when there is no session, and Sign out.

**States.**

| State | What is on screen |
| --- | --- |
| Signing in | The button reads "Signing in…" and is disabled; the fields stay as typed. |
| Success | The portal opens on Clubs. |
| Wrong email or password | Under the form: "The email or the password is wrong." The email stays, the password is cleared. |
| Not a platform admin | Under the form: "This portal is for the platform admin only." The session is not kept. |
| Network or API down | Under the form: "Something went wrong. Please try again." |

**Copy.**

| Key | Arabic | English |
| --- | --- | --- |
| appName / portal | مرمى 90 / بوابة المنصة | Marmah 90 / Platform portal |
| email | البريد الإلكتروني | Email |
| password | كلمة المرور | Password |
| signIn | تسجيل الدخول | Sign in |
| signingIn | جارٍ تسجيل الدخول… | Signing in… |
| errorCredentials | البريد أو كلمة المرور غير صحيحة. | The email or the password is wrong. |
| errorNotSuperAdmin | هذه البوابة لمشرف المنصة فقط. | This portal is for the platform admin only. |
| errorGeneric | حدث خطأ ما. حاول مرة أخرى. | Something went wrong. Please try again. |

**Club-specific / Marmah 90.** Everything on this screen is Marmah 90.

**Failure path.** Nothing is written, no session is stored, and the form says which of the three
things went wrong rather than one vague message.

---

## 2. Clubs

**Purpose.** The platform at a glance, club by club: who they are, where, whether they are live,
what they earn, and whether anyone is actually booking. **Entry point.** The first screen after
sign-in, and the Clubs item in the frame.

**States.**

| State | What is on screen |
| --- | --- |
| Loading | "Loading…" |
| Empty platform | "No club yet." |
| Empty filter | "No club matches these filters." and the way to clear them. |
| Error | "Something went wrong. Please try again." and a Try again button. |
| Success | One row per club: name (and Arabic name under it), city, status, commission, confirmed bookings, bookings in the last 30 days, players who booked, slots ahead, last booking. A club with no bookings still has a row, with zeros. |
| Filtered | The same table, narrowed by status and by city; Clear filters appears once a filter is set. |

**Copy.**

| Key | Arabic | English |
| --- | --- | --- |
| clubs | النوادي | Clubs |
| allStatuses | كل الحالات | All statuses |
| allCities | كل المدن | All cities |
| clearFilters | إزالة الفلترة | Clear filters |
| emptyClubs | لا يوجد نادٍ بعد. | No club yet. |
| emptyFiltered | لا يوجد نادٍ بهذه الفلترة. | No club matches these filters. |
| club / city / status / commission | النادي / المدينة / الحالة / العمولة | Club / City / Status / Commission |
| confirmedBookings | حجوزات مؤكدة | Confirmed bookings |
| bookingsLast30 | حجوزات آخر ٣٠ يومًا | Bookings in 30 days |
| playersWhoBooked | لاعبون حجزوا | Players who booked |
| slotsAhead | مواعيد قادمة | Slots ahead |
| lastBooking | آخر حجز | Last booking |
| statusActive / statusPending / statusInactive | نشط / في الانتظار / موقوف | Active / Pending / Inactive |

**Club-specific / Marmah 90.** The club's name, its Arabic name, its city and its commission are
the club's. The frame, the column headings, the statuses and the figures are Marmah 90's reading of
the platform.

**Failure path.** The list is never silently empty: a failed read says so and offers to try again. If
the figures endpoint alone fails, the clubs still list and their figures read zero, which is a number
the admin can question rather than a blank cell they cannot.

---

## 3. One club

**Purpose.** Everything the platform may change about a club, and who administers it. **Entry
point.** The club's name in the Clubs table.

**States.**

| State | What is on screen |
| --- | --- |
| Loading | "Loading…" |
| Error | "Something went wrong. Please try again." and Try again. |
| No logo | The 90 tile as the club's mark. |
| Logo chosen, not yet stored | The chosen image in place of the mark while the upload runs. |
| Logo refused | "The logo was not uploaded. Please try again." and the previous mark back. |
| Clean form | Save disabled: there is nothing to save. |
| Changed form | Save enabled. Leaving the screen or reloading asks first: "You have unsaved changes. Leave anyway?" |
| Saved | "Saved." next to the button, and the header takes the new name. |
| Save refused | "It was not saved. Please try again." and every field keeps what was typed. |
| No admin yet | "This club has no admin yet." above the form. |
| Admin created | "The account is created. The temporary password went to" and the admin's address. The form is cleared. |
| Admin refused | "The account was not created. Check the details and try again." and the details stay. |

**Copy.**

| Key | Arabic | English |
| --- | --- | --- |
| back | رجوع | Back |
| name / nameAr | الاسم / الاسم بالعربية | Name / Arabic name |
| description | الوصف | Description |
| addressLine | العنوان | Address |
| contactPhone | هاتف التواصل | Contact phone |
| logo / uploadLogo | الشعار / رفع شعار | Logo / Upload a logo |
| logoHint | صورة PNG أو JPG أو WebP، أقل من ٢ ميغابايت. | A PNG, JPG or WebP image, under 2 MB. |
| save / saving / saved | حفظ / جارٍ الحفظ… / تم الحفظ. | Save / Saving… / Saved. |
| errorSave | لم يتم الحفظ. حاول مرة أخرى. | It was not saved. Please try again. |
| errorLogo | لم يتم رفع الشعار. حاول مرة أخرى. | The logo was not uploaded. Please try again. |
| unsavedChanges | لديك تغييرات لم تُحفظ. هل تريد المغادرة؟ | You have unsaved changes. Leave anyway? |
| applicantContact | بيانات مقدّم الطلب | Applicant contact |
| readOnly | لا يمكن تعديله من هنا | Not editable here |
| admins / addAdmin | المشرفون / إضافة مشرف | Admins / Add an admin |
| adminFullName / adminPhone | الاسم الكامل / الهاتف | Full name / Phone |
| adminsEmpty | لا يوجد مشرف لهذا النادي بعد. | This club has no admin yet. |
| adminCreated | تم إنشاء الحساب. وصلت كلمة المرور المؤقتة إلى | The account is created. The temporary password went to |
| errorAdmin | لم يُنشأ الحساب. تحقق من البيانات وحاول مرة أخرى. | The account was not created. Check the details and try again. |

**Club-specific / Marmah 90.** The club's mark, name, Arabic name, description, address, phone,
status and commission are the club's. The form, the labels, the applicant block and the admin form
are Marmah 90's. The applicant's name and email are shown but not editable: they are the person who
registered the club, not a club field.

**Failure path.** Nothing is lost on a refusal: the fields keep what was typed, the logo falls back
to the previous mark, and the admin form keeps the details so a wrong email can be corrected rather
than retyped.

---

## 4. Requests

**Purpose.** Decide on the clubs that asked to join, with enough of what they wrote to decide well.
**Entry point.** The Requests item in the frame.

**States.**

| State | What is on screen |
| --- | --- |
| Loading | "Loading…" |
| Empty queue | "No request is waiting." |
| Error | "Something went wrong. Please try again." and Try again. |
| Waiting | One card per pending club: name, city, address, applicant's name, phone and email, and the note they wrote. Approve and Reject. |
| Refusing | A reason box appears in place of the two buttons, with Reject and Cancel. |
| No reason typed | "Write a reason first." and nothing is sent. |
| Approved | "The club is approved and active." and the card leaves the queue. |
| Refused | "The request is refused." and the card leaves the queue. |
| Decision refused by the API | "The decision was not saved. Please try again." and the card stays. |

**Copy.**

| Key | Arabic | English |
| --- | --- | --- |
| requests | طلبات التسجيل | Requests |
| emptyRequests | لا توجد طلبات في الانتظار. | No request is waiting. |
| approve / reject / cancel | قبول / رفض / إلغاء | Approve / Reject / Cancel |
| reason | سبب الرفض | Reason for refusal |
| reasonRequired | اكتب سبب الرفض أولًا. | Write a reason first. |
| approved | تم قبول النادي وأصبح نشطًا. | The club is approved and active. |
| rejected | تم رفض الطلب. | The request is refused. |
| errorDecision | لم يُحفظ القرار. حاول مرة أخرى. | The decision was not saved. Please try again. |

**Club-specific / Marmah 90.** Everything the applicant typed is theirs, shown as they wrote it. The
cards, the buttons and the two decisions are Marmah 90's.

**Failure path.** A refusal is never sent without a reason, and a decision that the API rejects
leaves the club in the queue so the admin can try again rather than believe it was settled.

---

## 5. Totals

**Purpose.** The whole platform in eight numbers. **Entry point.** The Totals item in the frame.

**States.**

| State | What is on screen |
| --- | --- |
| Loading | "Loading…" |
| Error | "Something went wrong. Please try again." and Try again. |
| Success | Active clubs, pending clubs, inactive clubs, confirmed bookings, cancelled bookings, bookings in 30 days, players who booked, slots ahead. |

**Copy.**

| Key | Arabic | English |
| --- | --- | --- |
| totals | الإجماليات | Totals |
| clubsActive / clubsPending / clubsInactive | نوادٍ نشطة / نوادٍ في الانتظار / نوادٍ موقوفة | Active clubs / Pending clubs / Inactive clubs |
| confirmedBookings / cancelledBookings | حجوزات مؤكدة / حجوزات ملغاة | Confirmed bookings / Cancelled bookings |
| bookingsLast30 | حجوزات آخر ٣٠ يومًا | Bookings in 30 days |
| playersWhoBooked / slotsAhead | لاعبون حجزوا / مواعيد قادمة | Players who booked / Slots ahead |

**Club-specific / Marmah 90.** Nothing on this screen is club-specific: it is the platform's own
count, and that is the point of it.

**Failure path.** A failed read says so and offers to try again, rather than showing a row of zeros
that would read as a platform with nothing on it.

---

## Screenshots

Taken from the portal built from this branch and served on staging, against the staging API and the
staging data, in both languages. Files and what each shows are listed in
`PHASE-D-SCREENS-SHOTS.md` next to this file.
