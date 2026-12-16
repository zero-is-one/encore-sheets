## Sync, backup and Trash

**Sync** keeps several devices the same. **Backup** keeps a copy in case a device is lost. **Trash** holds what you delete. All three are in the **Tools** menu.

### Sync your devices

Open **Tools** › **Sync** and choose what to sync with:

- **Another device:** both devices need Encore Sheets open on the same Wi-Fi; two Android devices can use **Bluetooth** instead. On one, choose **Host** and **Start hosting**. On the other, choose **Join** and pick the first. Check that both show the same code, then tap **Accept**. If the device isn't listed, use **Connect by IP address**.
- **Cloud folder:** every device that syncs with the same folder gets the same library. Choose an account, such as Google Drive, Dropbox, OneDrive, Nextcloud or a WebDAV server, and a new, empty folder. Don't change the files in it by hand.
- **Merge from a backup:** brings scores, setlists and changes from a backup file or a snapshot into this library, with the options you choose, instead of replacing it.

Sync runs when you start it. Before anything changes you see what would move each way, sorted into kinds such as **New scores**, **Details** and **Annotations**. Tap a kind's name to leave it out, or tap what crosses to leave out single scores. Then tap the **Sync** button.

![What crosses each way: to this device on the left, to the other side on the right](figures/sync-sides.html)

**Options** sets the rest:

- **Direction:** **Both ways**, or update only one side.
- **When both changed:** **Newest change wins** is the usual choice. **Ask me** shows both versions and lets you pick, and other choices always use one side or only add what's new.
- **What syncs:** new scores, deletions, details, annotations, MIDI, setlists and libraries, and whether audio files go along. Scores deleted by a sync go to Trash.

When two devices sync directly, the host's options count.

Sync works both ways unless you choose otherwise: what you change on one device reaches the others, and a score you delete goes to Trash on them too. Encore remembers what both sides had after the last sync, so with **Newest change wins** the side you changed since then wins, even if a device's clock is wrong.

**Markings** are then put together page by page. If you marked page 1 on one device and page 2 on another, you get both. If the same page was marked on both, the newer version shows and the other is kept in a hidden layer of that score, named like "From Anna's iPad, Dec 16". Show it in **Layers** to compare, and delete it when you no longer need it. Before you sync, and again afterwards, Encore says how many scores this happened to.

If updating only one side would replace newer markings, or a sync would delete many scores, Encore asks first.

### Back up your library

- **Backup** keeps a copy of your library in your own cloud storage, so it comes back if this device is lost. Open **Tools › Backup** and pick a service: Google Drive, Dropbox, OneDrive, Nextcloud or a WebDAV server. The first backup starts once you've signed in, and only new or changed files are uploaded after that.
  Choose **Daily**, **Weekly** or **Monthly**, and what goes in: **Recordings & practice tracks**, **App settings** and **Pedal & MIDI bindings**. Backups wait for Wi‑Fi unless **Use cellular data** is on. They run while the app is open; on Android they can also run in the background. One that was missed runs when you next open the app.
  For each device Encore keeps the newest 3 backups, plus the last one of each of the 4 weeks and 6 months before. So if something goes wrong in your library you can go back to a copy from before it, and what you delete stays in your cloud until the last backup holding it goes. A library with no scores isn't backed up, so it never takes the place of a good copy.
  Backups are ordinary files in a folder named Encore Sheets Backup and aren't encrypted, so anyone who can open that cloud account can read them.
  Once your library has more than 3 scores the app offers, once, to set this up. The bottom of the **Tools** menu shows how backups stand, and turns red when they stop working, or when a backup is more than 3 days late: tap it to see why. If some files couldn't be read, the rest is still backed up and the line says how many were left out.
- **Restore a backup…** lists the backups in your cloud, from this device and your others, with the date and how many scores and setlists each one holds. On a new device, pick **Restore my library** on the welcome screen and sign in to the same account. Your titles, setlists and markings come first, and you can play while the PDFs download: a score you open goes first. Restoring replaces the library on this device, and a snapshot of it is kept first.
- **Backup files on this device**, also in Backup, saves your whole library to one file. Automatic ones are on from the start: one a week while Encore is open, keeping the newest three. Change how often, how many to keep or where they go, or turn them off, under **Automatic backups**. These files are lost if the device is, so until you set up cloud backup the **Tools** menu says **Backed up on this device only**; tap it to choose a service. On Android, uninstalling Encore deletes them too, unless you saved a copy elsewhere.
  When the device is short of space, only the newest automatic backup is kept. If a new one still doesn't fit, it's skipped and the one you have stays; **Backup** and the **Tools** menu say so, and the backup is made once there's room. Backups you made yourself are never deleted automatically.
  Two switches choose whether backups also hold your **App settings** (preferences, assistant connections, search history, import options) and your **Pedal & MIDI bindings** (the keys and MIDI messages that turn pages and run actions). They apply to every backup, manual and automatic. A score's own MIDI messages are part of the library and always go in.
  **Restore** replaces the whole library with the backup (a snapshot of it is kept first). To merge a backup into this library instead, use **Sync › Merge from a backup**; each screen links to the other.
  When you restore, **Restore app settings** and **Restore pedal & MIDI bindings** choose whether those come back too; turned off, this device keeps its own. Only the parts the backup holds are offered.

### If something goes wrong

- **If your changes can't be saved**, a bar along the bottom says so and stays until they are. Encore keeps trying by itself, so keep it open. When the device is full, tap **Free up space** to see how much your backups take and delete the older automatic ones, or delete apps or files you don't need. Encore sets a little space aside for this, so the changes you've just made can usually still be saved. While the page is locked you only see a small warning sign in the corner.
- Encore also checks your library once a day and keeps a small **daily snapshot** of it on the device: scores' details, markings and setlists, without PDFs or recordings. The newest seven are kept.
- **If your library doesn't open**, Encore says so when it starts and lists the snapshots and backups on the device, newest first. Tap **Open** on one to go back to it, or choose a backup file. Scores added since then come back from their PDFs, without their markings. If there is no copy, **Start again from the PDFs** makes a new library from the PDFs on the device. The damaged file is never deleted, and you can save it, or share the error log, for support.
- **Tools › Support › Share diagnostics** sends details of your device and a short log of errors, and only when you share it. The log leaves out file names and score titles.

### Trash

- Deleted scores wait in **Trash** for 30 days, with their markings, bookmarks and setlist places. Tap **Recover** to bring one back.
- **Trash** also keeps a score as it was before you changed its pages, marked **Earlier version** with its page count and when it was changed. It holds the PDF with the ink, buttons, links and bookmarks it had then.
  **Restore** puts that version back in the score. The version it replaces goes to Trash in its turn, with any markings made since, so you can switch back. **Open as a separate score** makes a new score from it and leaves the current one alone. **Delete** erases it.
  Earlier versions are erased after 30 days too. Encore keeps the newest 5 of each score; if they all take more than 1 GB together, the oldest go first, but each score keeps its newest one. They stay on this device and aren't part of sync or backups. When a sync replaces a score's pages with ones changed on another device, the version that was here goes to Trash as well.
  If you delete the score itself, its earlier versions stay in Trash. Recover the score to restore one, or open one as a separate score. They are erased for good along with the score.
