# Neonote 1.0.11

Package: `io.aistra.neonote.note`  
versionName: `1.0.11`  
versionCode: `2012`

## Fixes

- MomoTalk: chats created from a student variant now keep the variant (e.g. `小鸟游星野 · 泳装`), so different forms of the same student are distinguishable in chat titles, the chat page and the chat list.
- MomoTalk: student names and variant names now have English and Korean translations (from SchaleDB) for 245/518 roster entries; unmatched entries and es/ru fall back to Japanese/English. Variants of the same student stay distinguishable in every language (e.g. `Takanashi Hoshino · Swimsuit` / `타카나시호시노 · 수영복`).
- MomoTalk: the "Remark" (备注) and "Teacher avatar" (老师头像) settings from Character settings are now applied — the teacher's messages show the remark as a name label and the chosen avatar when set.
- Home: removed the delete button from the top-right corner of existing note cards to prevent accidental deletion. Swipe gestures remain the deliberate way to delete a note.
- Floating ball: the pop-up option capsules are smaller (height, width, icon, label and spacing reduced) so they take less room over the note list.
- Home: the search action was moved from the app bar title to a long-press on the floating ball. Tap still opens the add menu.

## Upgrade notes

- In-place update: local data (notes, tags, chats, messages, settings, MomoTalk groups/avatars) is preserved.
- New chat fields (`variant`, `variant_names`) are optional and fall back to empty for chats created by older versions, so existing data loads unchanged.

## Verification

- `dart analyze`: no new issues (3 pre-existing errors in main.dart/workbench.dart remain, unrelated to this release).
- APKs are debug-signed test builds. Production distributions should be re-signed.
