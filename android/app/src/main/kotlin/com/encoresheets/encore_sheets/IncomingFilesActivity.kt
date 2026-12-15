package com.encoresheets.encore_sheets

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle

/**
 * Receives files opened with or shared to the app, shows nothing, and
 * brings the app forward. Other apps may start this activity inside their
 * own task; were it MainActivity, that would be a second copy of the app on
 * the same library. It stays until the files are copied: the right to read
 * them ends when it does.
 */
class IncomingFilesActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uris = if (savedInstanceState == null) files(intent) else emptyList()
        if (uris.isEmpty()) {
            // Made again by the system (the files were received before).
            finish()
            return
        }
        IncomingFiles.receive(this, uris) { finish() }
        startActivity(
            Intent(this, MainActivity::class.java).addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP,
            ),
        )
    }

    @Suppress("DEPRECATION")
    private fun files(intent: Intent): List<Uri> {
        val sent = when (intent.action) {
            Intent.ACTION_VIEW -> listOfNotNull(intent.data)
            Intent.ACTION_SEND ->
                listOfNotNull(intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
            Intent.ACTION_SEND_MULTIPLE ->
                intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM).orEmpty().filterNotNull()
            else -> emptyList()
        }
        if (sent.isNotEmpty()) return sent.distinct()
        val clip = intent.clipData ?: return emptyList()
        return (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }.distinct()
    }
}
