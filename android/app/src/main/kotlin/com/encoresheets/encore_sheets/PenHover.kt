package com.encoresheets.encore_sheets

import android.view.MotionEvent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Tells the app when a pen hovering over the glass moves out of range
 * ("encore/pen_hover", see pen_hover.dart). Flutter reports a hovering
 * pen's moves but not its leaving. A pen also leaves just before it touches.
 */
class PenHover(messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "encore/pen_hover")

    fun watch(event: MotionEvent) {
        if (event.actionMasked != MotionEvent.ACTION_HOVER_EXIT) return
        when (event.getToolType(event.actionIndex)) {
            MotionEvent.TOOL_TYPE_STYLUS, MotionEvent.TOOL_TYPE_ERASER ->
                channel.invokeMethod("left", null)
        }
    }
}
