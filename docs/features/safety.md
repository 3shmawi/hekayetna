# Safety: terms, reports, hiding, leaving (spec 19)

For everyone, no flag. Spec and decisions:
[designs/19-safety-and-leaving.md](../designs/19-safety-and-leaving.md).

## When a report arrives (owner)

`.github/workflows/reports-check.yml` runs every day at 07:41 UTC and
**fails while any report is open**, so GitHub emails you. Its log is public
and shows only the number. It needs the secrets `ENV_PROD_JSON` and
`SUPABASE_SECRET_KEY`.

1. Supabase → Table editor → `content_reports`, rows with `status = open`.
   `target_type` + `target_id` say what it is, `reported_user_id` who added
   it, `reason` and `note` why.
2. Open the content only as far as you need to judge it. `child_safety`
   first, the same day.
3. If it breaks the terms: delete the story or photo row (then its file in
   Storage), or ban the account in Authentication → Users.
4. Set `status` to `closed` and `closed_at` to now.

Reporters and families are never told who reported whom.

## Rules

- **Terms**: asked before the first contribution, kept on the phone per
  account and in `terms_acceptances`. Changing the rules in a way that
  matters → raise `Terms.version`, and everyone is asked again.
- **Reports**: only through `report_content()`, for things the caller can
  see; one open report per person and thing, 50 a day at most, note up to 500
  characters. No member can read the table, not even the family owner.
- **Hide a member**: `member_blocks`, one-sided. `can_access_story` and
  `can_access_photo` leave out what a hidden member shared, so lists, files,
  sync and the words of stories follow. `notify` sends no push for it.
- **Leave**: the `leave-family` function. The last one out deletes the family.
- Recordings aren't scanned or filtered automatically.

## Empty families from before

Families whose last member left before migration `0017` are still there:

```sql
select public.empty_family_count();
```

Deleting them can't be undone, so nothing does it for you.

## Analytics

`terms_accepted` (`version`) · `content_reported` (`target`, `reason`) ·
`member_hidden` · `member_shown` · `photo_deleted` · `person_removed` ·
`family_left` (`last_member`). No ids, names or notes.

## Demo & post

- **Hook**: your family's stories, on your family's terms.
- **Scenario**: open a story → Report → pick a reason → send; People &
  members → hide someone → show them again.
- **English**: You decide who hears a story, and now you can report, hide or
  leave in two taps.
- **بالعربي**: إنت اللي بتقرر مين يسمع حكايتك. ودلوقتي تقدر تبلّغ أو تخفي أو تسيب
  العيلة في ضغطتين.
- **Hashtags**: #Hekayetna #حكايتنا #FamilyStories
