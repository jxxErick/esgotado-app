package br.dev.erick.soldout

import android.view.accessibility.AccessibilityManager
import android.view.accessibility.AccessibilityManager.TouchExplorationStateChangeListener
import io.flutter.plugin.common.EventChannel

/**
 * Whether the fingers explore the screen, which is what TalkBack makes them do. Flutter takes any service that looks at
 * the screen for a reader, and a password manager is one of them.
 */
class ScreenReaderStream(private val manager: AccessibilityManager) : EventChannel.StreamHandler {
    private var listener: TouchExplorationStateChangeListener? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        events.success(manager.isTouchExplorationEnabled)
        listener = TouchExplorationStateChangeListener(events::success)
            .also(manager::addTouchExplorationStateChangeListener)
    }

    override fun onCancel(arguments: Any?) = stop()

    fun stop() {
        listener?.let(manager::removeTouchExplorationStateChangeListener)
        listener = null
    }
}
