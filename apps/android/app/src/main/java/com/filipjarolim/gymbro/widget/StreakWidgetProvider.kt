package com.filipjarolim.gymbro.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import com.filipjarolim.gymbro.R
import com.filipjarolim.gymbro.data.JsonFileStore
import com.filipjarolim.gymbro.data.WorkoutSession
import kotlinx.serialization.builtins.ListSerializer
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit

/** Home-screen streak widget — reads the same workout-history.json as the app. */
class StreakWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val streak = computeStreak(context)
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_streak)
            views.setTextViewText(R.id.widget_streak_value, streak.toString())
            views.setTextViewText(
                R.id.widget_streak_label,
                if (streak == 1) "day streak" else "day streak",
            )
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    private fun computeStreak(context: Context): Int {
        val files = JsonFileStore(context)
        val history = files.read(
            "workout-history.json",
            ListSerializer(WorkoutSession.serializer()),
            emptyList(),
        )
        if (history.isEmpty()) return 0
        val days = history.mapNotNull { session ->
            runCatching {
                Instant.parse(session.endedAt ?: session.startedAt)
                    .atZone(ZoneId.systemDefault())
                    .toLocalDate()
            }.getOrNull()
        }.toSortedSet().reversed()
        var streak = 0
        var cursor = LocalDate.now()
        for (day in days) {
            val gap = ChronoUnit.DAYS.between(day, cursor)
            if (gap > 1) break
            if (gap == 1L || (gap == 0L && streak == 0)) {
                streak++
                cursor = day
            } else if (gap == 0L) {
                continue
            } else {
                break
            }
        }
        return streak
    }
}
