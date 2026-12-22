package com.encoresheets.encore_sheets

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Receives encore:// links, shows nothing, and hands them to the app. As
 * with [IncomingFilesActivity], other apps may start this inside their own
 * task; were it MainActivity, that would be a second copy of the app on the
 * same library.
 */
class LinkActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val link = intent?.data
        if (savedInstanceState == null && link?.scheme == "encore") {
            startActivity(
                Intent(Intent.ACTION_VIEW, link, this, MainActivity::class.java).addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                ),
            )
        }
        finish()
    }
}
