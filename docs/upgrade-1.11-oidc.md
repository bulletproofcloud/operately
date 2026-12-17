# Upgrading the Authentik fork from 1.9.0 to 1.11.0

The local branch `bpcs/1.11.0-oidc` combines [upstream 1.11.0](https://github.com/operately/operately/releases/tag/1.11.0) with the [fork’s OIDC setup](oidc-sso.md). Use an image built from this fork. The upstream image lacks the fork’s Authentik integration.

## Before changing production

1. **Preserve open edits first.** Ask users to copy visible work to a private file, save it explicitly, then verify the saved document in a second tab. For missing edits, check the recovery instructions below before opening the old editor.
2. Record the current image digest, deployment configuration and OIDC callback and logout URLs. Keep secrets in the existing secret store. Review Hex advisories for the locked dependencies before approving an image.
3. Back up PostgreSQL and attachment storage. Restore the backup into an isolated staging environment. Disable outgoing mail and webhooks there. Use a separate Authentik client with the staging host and the same access rules.
4. Rehearse the release migration on the restored database and check the migration log. Upstream adds 25 schema migrations, including task board backfills followed by removal of legacy status and Kanban columns. The fork retains the existing account identities migration. The new recovery table starts empty. Do not renumber or rerun the identities migration.
5. Verify existing account links and company access after signing in, an invite, an SSO error and retry, and logout through Authentik to `/logged_out`. Verify project and space boards, task counts, statuses, document history and attachment downloads against the original.
6. Run the editor checks below. Plan a maintenance window, stop writers, take a final backup, migrate once, then start the new version. Avoid serving both versions during migration. If rollback is necessary, stop writers and restore the pre-upgrade database and matching image and attachment state together. Rolling back only the image risks incompatibility with the new schema. Reconcile any writes made since the backup before restoring.

## Finding work lost on 1.9.0

Use the original browser profile, device and Operately origin. Leave any tab with visible edits open. In Firefox, visit a different page on the same site and open Storage Inspector with Shift+F9. Under Local Storage, look for keys beginning with `operately:rich-text-draft:form:` and ending with `:content`. Save each relevant value privately before revisiting the editor. The old editor removes entries it reads after 24 hours and can ignore a copy if the saved document has changed.

The JSON field `content` holds the local body. The field `baseContent` holds the earlier version. Neither includes the title. Check the document’s history for previously saved versions. The old local entries have no reliable user identity, so the new editor leaves them untouched. If the browser copy is gone and no save reached the server, a server backup cannot recover those keystrokes.

## Editor checks

- Edit the title and format some text in a Docs & Files document. Wait for “Private copy saved.” Open the editor as the same person in a second browser. Confirm both edits reappear. A different editor should see the shared version. Check that no activity, version or notification was created.
- Disconnect the network after opening the editor. Make another change and wait for the browser-only indicator. Reconnect and check that the private copy saves. With storage denied and the network offline, expect a warning. Copy work out before leaving if autosave is unavailable.
- If the first recovery request fails, edit while offline and reconnect. Check that the editor retrieves the server copy before sending new edits. If the copies differ, discard the browser copy and verify the server edits are still available. If the shared document also changed, expect a separate choice about the server copy.
- Start a slow upload and edit the title and body. Check that the private copy includes those edits and any completed attachments. The pending attachment should appear in the copy only after upload finishes.
- Try a new document at the hub root and in a folder. Each destination has a separate recovery copy. Saving, publishing or explicitly discarding should clear the corresponding recovery copy. A failed submission should retain it.
- Change a published document from another account and try saving an older open edit. Expect a version conflict. Preserve your text before reloading. Review both copies before replacing the shared document.

## Storage and scope

Private copies contain the title and rich-text body. Subscriber selection and unfinished uploads are excluded. During sustained editing, the editor sends a private snapshot about every two seconds. The server accepts snapshots up to 4 MiB. After a failed request the editor retries while open, including on reconnect. The browser keeps pending work in site storage and removes it when the server acknowledges it. Local storage can be read by anyone with access to that browser profile. Use separate profiles on shared computers.

Wait for “Private copy saved” before changing devices. If a cleanup request fails after a manual save or discard, an older copy can reappear. Compare it with the shared document before restoring it.

There is one server copy per person and document, or per person and destination for new documents. It persists until cleared, replaced or removed by a cascading database deletion. Include it in database backup and retention decisions. The two recovery endpoints are internal to the authenticated web editor. The external API, CLI, MCP tools, public links, template editor and comments have no access to private recovery copies.
