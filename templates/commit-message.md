# Commit message template

```
<type>: <imperative summary, ≤ 72 chars>

<What was wrong, in one or two sentences — the user-visible symptom and the cause.>

<What is true now, in one or two sentences.>

- Migration <file> (<applied | not applied>).
- <TC-…> tests; <changed tests and why>.
- <Docs: guides, feature docs, CHANGELOG, TESTS.md>.

Co-Authored-By: <agent name and model, if your team records it>
```

Types: `feat`, `fix`, `dev` (tooling/local dev), `docs`, `test`, `refactor`, `chore`.

Example:

```
fix: deleting a person frees their check-in code

Deleting a user in Portal admin failed with "This check-in code is already
used" when the person was a contact on two or more children: the profile
delete unlinked their contact entries one by one, and the first unlinked
entry clashed with the next one still carrying the same code.

Now a trigger before a profile is deleted unlinks all their contact entries
in one statement, clears the code on them and marks them Not signed up.

- Migration 20261229000002_deleted_person_frees_code (applied).
- TC-delete-user-frees-code. Portal admin guide, CHANGELOG, TESTS.md.
```

Use a heredoc so the message is exact:

```bash
git commit -F - <<'EOF'
fix: …
EOF
```
