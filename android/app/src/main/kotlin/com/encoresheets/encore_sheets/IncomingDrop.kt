package com.encoresheets.encore_sheets

import android.app.Activity
import android.content.ClipData
import android.content.ClipDescription
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.view.DragEvent
import android.view.View

/**
 * Files dragged from another app beside this one and dropped on the main
 * window. They go the way of shared files ([IncomingFiles]). Only system
 * drags come here: those inside the app, and drawing, are Flutter's own
 * touches. Score windows have no such listener, so they take no drops.
 */
class IncomingDrop private constructor(private val activity: Activity) : View.OnDragListener {
    private enum class Offer { NONE, MAYBE, FILES }

    /** What the drag under way brings. */
    private var offer = Offer.NONE

    override fun onDrag(view: View, event: DragEvent): Boolean {
        when (event.action) {
            DragEvent.ACTION_DRAG_STARTED -> {
                // (A drag this window started itself has a local state.)
                offer = if (event.localState != null) Offer.NONE else offer(event.clipDescription)
                return offer != Offer.NONE
            }
            DragEvent.ACTION_DRAG_ENTERED ->
                if (offer == Offer.FILES) IncomingFiles.setDragging(true)
            DragEvent.ACTION_DRAG_EXITED -> IncomingFiles.setDragging(false)
            DragEvent.ACTION_DROP -> {
                IncomingFiles.setDragging(false)
                return drop(event)
            }
            DragEvent.ACTION_DRAG_ENDED -> {
                IncomingFiles.setDragging(false)
                offer = Offer.NONE
            }
        }
        return true
    }

    private fun drop(event: DragEvent): Boolean {
        val uris = files(event.clipData)
        if (uris.isEmpty()) return false
        // The right to read them, held until they are copied. None is given
        // for files anyone may read.
        val permissions = activity.requestDragAndDropPermissions(event)
        IncomingFiles.receive(activity, uris) { permissions?.release() }
        return true
    }

    private fun files(clip: ClipData?): List<Uri> {
        if (clip == null) return emptyList()
        return (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
            .filter {
                it.scheme == ContentResolver.SCHEME_CONTENT || it.scheme == ContentResolver.SCHEME_FILE
            }
            .distinct()
    }

    /**
     * Until the drop, only the types of what is dragged are known. The
     * manifest says which are ours. One that can be opened but not shared
     * (plain text) is as likely a quote or a link as a file: it may be
     * dropped, but nothing is promised on screen.
     */
    private fun offer(description: ClipDescription?): Offer {
        if (description == null) return Offer.NONE
        val types = (0 until description.mimeTypeCount).map { description.getMimeType(it) }
        return when {
            types.any { handles(Intent(Intent.ACTION_SEND).setTypeAndNormalize(it)) } -> Offer.FILES
            types.any {
                handles(Intent(Intent.ACTION_VIEW).setDataAndTypeAndNormalize(ANY_FILE, it))
            } -> Offer.MAYBE
            else -> Offer.NONE
        }
    }

    /** Whether the app's own manifest takes [intent]. */
    private fun handles(intent: Intent): Boolean =
        intent.setPackage(activity.packageName).resolveActivity(activity.packageManager) != null

    companion object {
        private val ANY_FILE: Uri = Uri.parse("content://dropped/file")

        /** Takes drops anywhere on [activity]'s window. */
        fun attach(activity: Activity) {
            activity.findViewById<View>(android.R.id.content)
                .setOnDragListener(IncomingDrop(activity))
        }
    }
}
