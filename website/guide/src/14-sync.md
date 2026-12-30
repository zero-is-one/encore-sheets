## Sync, backup and Trash

**Sync** keeps several devices the same. **Backup** keeps copies in case a device is lost. **Trash** holds what you delete. All three are in the **Tools** menu.

### Sync your devices

Open **Tools** › **Sync** and choose what to sync with:

- **Another device** (**Device** on a phone held upright): both devices need Encore Sheets open on the same Wi-Fi; two Android devices can use **Bluetooth** instead. On one, choose **Host** and **Start hosting**. On the other, choose **Join** and pick the first. Check that both show the same code, then tap **Accept**. If the device isn't listed, use **Connect by IP address**.
- **Cloud folder:** every device that syncs with the same folder gets the same library. Choose an account, such as Google Drive, Dropbox, OneDrive, Nextcloud or a WebDAV server, and a new, empty folder. Don't change the files in it by hand.
- **Merge from a backup** (**Backup** on a phone held upright): brings scores, setlists and changes from a backup file or a snapshot into this library instead of replacing it. Whatever is newer stays, and nothing is deleted.

Sync runs when you start it. Before anything changes you see what would move each way, sorted into kinds such as **New scores**, **Details** and **Annotations**. Tap what crosses to see the list and leave out single scores. **Annotations**, **Audio** and **To the Trash** can be left out as a whole: tap the name. Then tap the **Sync** button. While Encore writes the changes, the page takes no edits for a moment; you can still turn pages.

![What crosses each way: to this device on the left, to the other side on the right](figures/sync-sides.html)

**Options** sets the rest:

- **Direction:** **Both ways** is the usual choice: the newest change wins. **Make this device match** gives this device what the other side has, and the choice below it does the opposite. One side then takes the other's version, also where its own is newer, and with **Delete scores** on it loses what the other doesn't have.
- **What syncs:** **Annotations**, **Audio** and **Delete scores** can be switched off. Everything else always goes along. Scores and setlists deleted by a sync go to Trash on a device. A cloud folder has no Trash, so what a sync deletes there is gone for good, also for the other devices that use it; the note under **Delete scores** says which side does what.

When two devices sync directly, the host's options count.

Sync works both ways unless you choose otherwise: what you change on one device reaches the others, and a score or setlist you delete goes to Trash on them too. Recover it on one device and it comes back on the others. Every part is put together on its own: change the composer on one device and add a tag, a bookmark or a score in a setlist on another, and you get all of it. Only when the same part was changed on both does the newest change win.

**Markings** are then put together page by page. If you marked page 1 on one device and page 2 on another, you get both. If the same page was marked on both, the newer version shows and the other is kept in a hidden layer of that score, named like "From Anna's iPad, Dec 16". Show it in **Layers** to compare, and delete it when you no longer need it. If you rearranged the pages on one device, what you marked on the other goes along with its page. If that page was deleted, the new markings go to such a hidden layer too. Before you sync, and again afterwards, Encore says how many scores this happened to.

If updating only one side would replace newer markings, or a sync would delete many scores, Encore asks first.

### Back up your library

**Tools › Backup** keeps copies of your library in the places you choose, so it comes back if this device is lost. One place is there from the start: **This device**. That copy is lost if the device is, so add at least one more.

- **Add a place:** pick a service (Google Drive, Dropbox, OneDrive, Nextcloud or a WebDAV server) and sign in. On Windows you can also choose a **USB or network folder**. You can add as many places as you like, also two accounts of the same service, but each needs an account or folder of its own. The first backup starts right away; after that only new and changed files are saved.
- **You don't need to do anything after that**, unless you choose to back up by hand (see **Schedule** below). Each place has a latest copy that is kept up to date: changes are saved shortly after you make them while the app is open, and when you put it away. Cloud places get them at most every few minutes. On Android the app can also save in the background. If a place can't be reached, the changes wait until it can.
- **Keep a copy of today** saves a copy that stays until you delete it, in all your places. Use it before a big tidy-up.
- **The top of Backup** says how your library stands, and so does the bottom of the **Tools** menu. There it's one small line while everything goes by itself, like "Backed up · 2 min ago". When a backup is waiting, the line says how far it goes and why, like "Backed up until 14:05 · offline".
- **When you need to do something**, the line in the **Tools** menu becomes a card that says what's wrong, with a button that helps: **Sign in again**, **Try again**, **Add a remote backup** or **See what to do**. It's red when a backup fails or there is none, and orange when another place that isn't on this device still has your library up to date. When the only backup is on this device, an orange card offers to **Add a remote backup**.
- If some files couldn't be read, the rest is still backed up and the app says how many are missing.

Tap a place to change how it works. Each place has its own settings:

- **Schedule, When to back up:** **Automatically** saves each change a moment after you make it. **Manually** saves only when you tap **Back up now**, at the top of **Backup** or on the place's page. Anything you change after that isn't in the backup until you tap it again. The bottom of the **Tools** menu shows when your last backup was.
- **Schedule, Checkpoints:** **Keep older copies too** keeps checkpoints beside the latest copy, so you can go back to something you deleted or changed. Choose one from every **Day**, **Week**, **2 weeks** or **Month**, and **How many to keep**, up to 12. When there's a new one, the oldest goes. New places keep 5, one from every week. In a place you back up manually, the older copies are simply the backups before the latest one, so there is only **How many to keep**. With the switch off only the latest copy is kept.
- **What goes in:** scores, markings and setlists are always in. **Recordings & practice audio**, **App settings** (preferences, search history, import options, tuning) and **Pedal & MIDI bindings** can be left out. The AI assistants you connected are never in a backup: they stay on the device they were paired with, and restoring a backup doesn't change them.
- **Backups here:** the copies in this place.
- **Change account** and **Use cellular data**, for a cloud place. Without cellular data, backups are only made on Wi‑Fi. On Windows, **Save to** changes the folder of the other kinds. The backups go in a folder named Encore Sheets Backup inside the one you choose.
- **Remove this place** stops backing up there. The backups already there are kept.

Good to know:

- Backups in a cloud account or on a drive are files in a folder named Encore Sheets Backup. They aren't encrypted, so anyone who can open that account or drive can read them. Don't change them by hand.
- A library with no scores isn't backed up, so it never takes the place of a good copy.
- On Android, uninstalling Encore deletes the backups on this device too.
- Once your library has more than 3 scores the app offers, once, to add a place in the cloud.

### Restore a backup

Open **Tools › Backup** and choose **Restore**. The list shows every copy in your places: the **Latest** one, the ones **Kept by you** and the **Checkpoints**, with icons for the places that have them. Copies from your other devices are listed with the device's name. Tap one, then choose what should happen:

- **Replace this library:** your library goes back to how it was in that copy. Open tabs and score windows close. A snapshot of your markings and setlists is kept first, and the last copy from before the restore stays in your places for 30 days. **Restore app settings** and **Restore pedal & MIDI bindings** choose whether those come back too. A copy made without recordings leaves the ones on this device alone, and so does a copy of this device that lacks the PDF of a score you still have.
- **Add to this library:** brings in what's missing or newer. You see every change first. This is the same as **Sync › Merge from a backup**.

If you see **Restore incomplete**, some files were missing or damaged. Open the library to see how many files came back and the first missing file. **Try again** retries the missing files. **Close** clears the warning and stops retries. If the files are still missing, try an earlier copy.

If a copy is in several places, **Take it from** lets you choose one. A copy on this device needs no download. A copy you kept yourself can be deleted here.

**Somewhere else…** looks in another account, in a folder, or in a backup file.

On a new device, pick **Restore my library** on the welcome screen and sign in to the same account. Your titles, setlists and markings come first, and you can play while the PDFs download: a score you open goes first. Search finds titles and composers at once, and the words printed inside your scores little by little, as the app reads the PDFs again.

If the download stops, the app tries again by itself, or tap **Try again**. If you connected the account again or moved the backup folder, choose it under the place's **Change account** or **Save to**, and the download goes on from there. **Stop downloading** gives up on the files that haven't come yet, so the library can be backed up again.

### Save a backup file

**Save a backup file…**, at the bottom of **Tools › Backup**, puts your whole library in one file that you can copy or send. Choose what goes in besides scores, markings and setlists, then tap **Save file**. The app doesn't update or delete this file. To open it again, use **Restore › Somewhere else… › A backup file**.

### If something goes wrong

- **If your changes can't be saved**, a bar along the bottom says so and stays until they are. Encore keeps trying by itself, so keep it open. When the device is full, tap **Free up space** to see how much the backups on this device take and delete the older ones, or delete apps or files you don't need. Encore sets a little space aside for this, so the changes you've just made can usually still be saved. While the page is locked you only see a small warning sign in the corner.
- Encore also checks your library once a day and keeps a small **daily snapshot** of it on the device: scores' details, markings and setlists, without PDFs or recordings. The newest seven are kept.
- **If your library doesn't open**, Encore says so when it starts and lists the snapshots and backups on the device: this device's own first, then those of other devices, with their name. Tap **Open** on one to go back to it, or choose a backup file. Scores added since then come back from their PDFs, without their markings. If there is no copy, **Start again from the PDFs** makes a new library from the PDFs on the device. The damaged file is never deleted, and you can save it, share the error log, or tap **Report a problem…** to [tell us](#start).
- **Settings › Support › Share diagnostics** sends details of your device and a short log of errors, and only when you share it. The log leaves out file names and score titles.

### Trash

- **Today** and **yesterday** in Trash follow the local calendar.
- Deleted scores and setlists wait in **Trash** for 30 days, then they are erased for good. Tap **Recover** to bring one back, or **Delete** to erase just that one now and free its space; **Empty Trash** erases everything. After you delete something, the message at the bottom also has **Undo** and **Open Trash**. When no scores are left, **Open Trash** is on the welcome screen too.
- A score comes back with its markings, bookmarks and setlist places.
- While a score is in Trash, its setlists leave it out: it isn't listed or counted, and doesn't play, print or get shared with them. Its place is kept, so when you recover it, it's back where it was, with the notes you wrote about it there.
- A setlist comes back with its running order, empty slots, notes and details, in the folder it was in. If that folder is gone, it goes to the one above it. Scores of it that are still in Trash keep their places; scores erased since then are left out.
- **Trash** also keeps a score as it was before you changed its pages or replaced its PDF, marked **Earlier version** with its page count and when it was changed. It holds the PDF with the ink, buttons, links and bookmarks it had then.
  **Restore** puts that version back in the score. The version it replaces goes to Trash in its turn, with any markings made since, so you can switch back. **Open as a separate score** makes a new score from it and leaves the current one alone. **Delete** erases it.
  Earlier versions are erased after 30 days too. Encore keeps the newest 5 of each score; if they all take more than 1 GB together, the oldest go first, but each score keeps its newest one. They stay on this device and aren't part of sync or backups. When a sync replaces a score's pages with ones changed on another device, the version that was here goes to Trash as well.
  If you delete the score itself, its earlier versions stay in Trash. Recover the score to restore one, or open one as a separate score. They are erased for good along with the score. The versions of one score are also under **File** in its [details](#library).
