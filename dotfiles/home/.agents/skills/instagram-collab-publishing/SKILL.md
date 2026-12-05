---
name: instagram-collab-publishing
description: Publish and verify an approved Instagram Collab post or carousel through the signed-in account. Use when the user asks to post with a named collaborator, send a Collabs invite, or share that published post to Stories.
---

# Instagram Collab publishing

Use the approved assets, caption, posting account and collaborator handle. Count the images, check their order and prepare one alt description per slide. For a 1080 × 1350 carousel, select 4:5 so the edges and slide numbers stay visible. If the caption points to the link in bio, verify that destination. Add a missing link alongside existing ones when the user authorized that profile change.

## Choose the publishing surface

Use the browser the user selected if it has a signed-in session for the posting account. In Codex desktop, the Instagram session in @Browser can differ from other Chrome sessions. Check the profile handle in the composer instead of assuming the account. On other agents, use the configured browser controls and the existing signed-in session. With `chrome-devtools-axi`, start with `pages` and `--help`. Use the selected browser's documented file chooser or native picker to select the ordered files. If signing in requires the user, hand them the login step.

If **Add collaborators** is missing from the web composer, use the signed-in Instagram app where available. On macOS, a paired iPhone may be accessible through iPhone Mirroring. The iPhone must be locked to connect. In the app, use **Tag people → Invite collaborator**.

## Publish and verify

1. In Instagram web, choose **New post → Post → Select from computer**. Select the ordered images in one batch where supported. Confirm the carousel count in the media gallery, set the aspect ratio and advance past **Edit** with the approved artwork.
2. Paste the caption. Open **Add collaborators**, search the exact handle, select the matching account and choose **Done**. Verify the handle remains in **Add collaborators**. Caption mentions and ordinary image tags are separate features.
3. Open **Accessibility** and fill each alt text field in image order. Check the cover, image count, posting account and collaborator once more. Select **Share** when the user has authorized publication. Keep unrelated sharing destinations off.
4. Verify publication from the posting account's profile and open the matching new post. Record its permalink and read the collaborator status on the live post while signed in. An invitation may be pending. The collaborator becomes a co-author after acceptance.
5. If the composer stalls or says **Post couldn't be shared**, check the profile in a separate tab before any retry. In the verified carousel workflow, the post and pending invitation were both live despite that error. If the post exists, verify its state and reuse its permalink. If the post exists without the expected invitation, check the existing post's collaborator controls before taking another action. Retry publication only after checking that there is no matching new post and the first attempt has finished.

## Share a published post to Stories

If the user requests Story sharing, use the live post's share action and look for **Add to story**. The desktop web share dialog may offer only message recipients. In that case, open the same post in the signed-in Instagram app and share the native post card from **Add to story → Your Story**. Keep the card tappable so it opens the original post. Verify the story from the profile ring or a share confirmation. If the app is unavailable or the phone is in use, state what is blocking the Story and preserve the live feed post.

Report the permalink, posting account and verified invitation status. Report Story sharing separately when requested.
