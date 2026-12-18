# Upgrading the Authentik fork from 1.11.0 to 1.12.0

Build the image from `bpcs/1.12.0-oidc`. This branch combines [Operately 1.12.0](https://github.com/operately/operately/releases/tag/1.12.0) with the fork's [OIDC integration](oidc-sso.md) and private document recovery. Keep the existing issuer, client, callback, logout and proxy settings.

## Before the upgrade

1. Ask editors to finish uploads, preserve any browser-only work and save changes they want to share. Autosave keeps a private copy. It does not publish changes.
2. Record the current image digest and configuration. Back up PostgreSQL and attachment storage together. Rehearse migration and recovery with an isolated copy before the production cutover.
3. Check for records that were deleted in the application but still exist in the database. The release permanently removes several types of soft-deleted data, including documents and folders. Deleting a parent also deletes its private recovery copies. Preserve anything you still need before migrating.
4. Allow time for exclusive table locks and attachment backfills. The attachment migrations scan documents and their versions. They do not scan the fork's private snapshots. Keep original files for any uploads that exist only in an unpublished edit.

## Migration

Stop writers and take a final backup. Run the release migration once, then start the new version. Avoid running both versions against the same database.

From the fork at `a718c565c`, expect 28 upstream migrations. The upstream timestamps precede the existing recovery migration `20261217145133`. Ecto can warn about the order. Check the set of applied migration IDs, since the highest ID alone cannot show whether this upgrade ran. Keep both fork migrations and their existing IDs. There is no new fork table or identity backfill.

If you need to roll back, stop writers and restore the matching database, attachments and previous image together. A schema rollback cannot recover purged records. Preserve any new work before restoring.

## Checks after restart

- Use Authentik to open a link with a query string and a fragment. Check that the same user retains company access. Test an invitation, a login retry and provider logout through `/logged_out`.
- For CLI browser login, verify that a terminal stays pending until you approve it in the browser. Deny a second request and check that the terminal receives no access.
- Run the [document recovery checks](upgrade-1.11-oidc.md#editor-checks). Open a draft saved before the upgrade, verify its title and formatted text, and check a completed upload. Confirm another person sees only the shared version. Check document history, image captions and attachment downloads after a manual save.
- Check existing project and goal discussions, Work Map and KPI settings, and any desktop sign-ins in use.
