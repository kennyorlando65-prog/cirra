package com.cirra.cirra

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Home-screen widget: current city, temperature, condition and high/low.
 *
 * Extends the plugin's [HomeWidgetProvider], which hands us the shared
 * preferences the Flutter side writes through `HomeWidget.saveWidgetData`.
 * Because those values are persisted, the widget keeps showing the last known
 * weather with no network — which is the whole point of a widget.
 *
 * Tapping anywhere opens the app.
 */
class CirraWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.cirra_widget)

            val place = widgetData.getString("place", null) ?: "Cirra"
            val temp = widgetData.getString("temp", null) ?: "--"
            val condition = widgetData.getString("condition", null) ?: "Open the app"
            val high = widgetData.getString("high", null) ?: "--"
            val low = widgetData.getString("low", null) ?: "--"

            views.setTextViewText(R.id.widget_place, place)
            views.setTextViewText(R.id.widget_temp, temp)
            views.setTextViewText(R.id.widget_condition, condition)
            views.setTextViewText(R.id.widget_range, "$high / $low")

            // Tapping the widget opens the app.
            val pendingIntent = HomeWidgetLaunchIntent.getActivity(
                context,
                MainActivity::class.java
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
