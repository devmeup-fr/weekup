package com.devmeup.my_alarms

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.graphics.Typeface
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.style.ForegroundColorSpan
import android.text.style.StrikethroughSpan
import android.text.style.StyleSpan
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Widget « Prochaine alarme », en trois tailles :
 * - petit : l'heure et le jour ;
 * - moyen : la prochaine alarme en détail (nom, répétition, jours), un
 *   bouton Ignorer (sans ouvrir l'app) et un bouton Vacances ;
 * - grand : en plus, la semaine comme dans le planning de l'app.
 *
 * L'app enregistre les prochaines sonneries et la semaine (horodatages +
 * libellés déjà traduits) ; le widget saute ce qui est passé, ce qui le
 * garde juste même si l'app n'est pas rouverte.
 */
class NextAlarmWidget : HomeWidgetProvider() {

    private enum class Size { SMALL, MEDIUM, LARGE }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) render(context, appWidgetManager, id, widgetData)
    }

    /** Avant Android 12, la mise en page suit la taille choisie à la main. */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        render(context, appWidgetManager, appWidgetId, HomeWidgetPlugin.getData(context))
    }

    private fun render(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        data: SharedPreferences,
    ) {
        val state = State.read(data)
        val views = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // Le lanceur choisit la plus grande mise en page qui tient
            RemoteViews(
                mapOf(
                    SizeF(40f, 40f) to build(context, Size.SMALL, state),
                    SizeF(180f, 110f) to build(context, Size.MEDIUM, state),
                    SizeF(250f, 300f) to build(context, Size.LARGE, state),
                ),
            )
        } else {
            val options = manager.getAppWidgetOptions(id)
            val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
            val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
            val size = when {
                width >= 250 && height >= 300 -> Size.LARGE
                width >= 180 && height >= 110 -> Size.MEDIUM
                else -> Size.SMALL
            }
            build(context, size, state)
        }
        manager.updateAppWidget(id, views)
    }

    private fun build(context: Context, size: Size, s: State): RemoteViews {
        val layout = when (size) {
            Size.SMALL -> R.layout.next_alarm_widget_small
            Size.MEDIUM -> R.layout.next_alarm_widget
            Size.LARGE -> R.layout.next_alarm_widget_large
        }
        val views = RemoteViews(context.packageName, layout)
        views.setOnClickPendingIntent(R.id.widget_root, launch(context, null))

        val next = s.next
        if (next == null) {
            views.setViewVisibility(R.id.widget_time, View.GONE)
            views.setTextViewText(R.id.widget_day, s.text("empty"))
        } else {
            views.setViewVisibility(R.id.widget_time, View.VISIBLE)
            views.setTextViewText(R.id.widget_time, next.getString("time"))
            views.setTextViewText(R.id.widget_day, s.dayLabel(next))
        }
        if (size == Size.SMALL) return views

        views.setTextViewText(R.id.widget_header, s.text("header"))

        // Ignorer : saute cette sonnerie (ou annule le rappel différé) en
        // arrière-plan, voir onNextAlarmWidgetAction côté Dart
        val nextId = next?.optInt("id", -1) ?: -1
        views.setViewVisibility(R.id.widget_ignore, if (nextId < 0) View.GONE else View.VISIBLE)
        if (next != null && nextId >= 0) {
            s.text("ignore").takeIf { it.isNotEmpty() }
                ?.let { views.setContentDescription(R.id.widget_ignore, it) }
            val uri = Uri.Builder()
                .scheme("weekup")
                .authority("ignore")
                .appendQueryParameter("id", nextId.toString())
                .appendQueryParameter("t", next.getLong("t").toString())
                .appendQueryParameter("snooze", next.optBoolean("snooze").toString())
                .build()
            views.setOnClickPendingIntent(
                R.id.widget_ignore,
                HomeWidgetBackgroundIntent.getBroadcast(context, uri),
            )
        }
        views.setTextViewText(R.id.widget_vacation, s.text("vacation"))
        views.setInt(
            R.id.widget_vacation,
            "setBackgroundResource",
            if (s.vacation != null) R.drawable.widget_pill_on else R.drawable.widget_pill,
        )
        views.setTextColor(
            R.id.widget_vacation,
            if (s.vacation != null) NIGHT else Color.WHITE,
        )
        views.setOnClickPendingIntent(
            R.id.widget_vacation,
            launch(context, Uri.parse("weekup://vacation")),
        )

        // Nom · répétition, puis les jours en bulles
        val detail = listOf(next?.optString("label"), next?.optString("schedule"))
            .filter { !it.isNullOrEmpty() }
            .joinToString(" · ")
        views.setViewVisibility(R.id.widget_detail, if (detail.isEmpty()) View.GONE else View.VISIBLE)
        views.setTextViewText(R.id.widget_detail, detail)

        val days = next?.optString("days").orEmpty()
        views.setViewVisibility(R.id.widget_days, if (days.length == 7) View.VISIBLE else View.GONE)
        if (days.length == 7) {
            for (i in 0 until 7) {
                val on = days[i] == '1'
                val dayId = DAY_IDS[i]
                views.setTextViewText(dayId, s.dayLetter(i))
                views.setInt(
                    dayId,
                    "setBackgroundResource",
                    if (on) R.drawable.widget_day_on else R.drawable.widget_day_off,
                )
                views.setTextColor(dayId, if (on) NIGHT else MUTED)
            }
        }

        val banner = s.vacationBanner()
        views.setViewVisibility(R.id.widget_banner, if (banner == null) View.GONE else View.VISIBLE)
        views.setTextViewText(R.id.widget_banner, banner ?: "")

        if (size == Size.LARGE) fillWeek(context, views, s)
        return views
    }

    /** Sept jours à partir d'aujourd'hui, comme le planning de l'app. */
    private fun fillWeek(context: Context, views: RemoteViews, s: State) {
        views.setTextViewText(R.id.widget_week_title, s.text("week"))
        views.setOnClickPendingIntent(R.id.widget_week, launch(context, Uri.parse("weekup://planning")))

        val today = startOfDay(System.currentTimeMillis())
        val days = s.week.filter { it.getLong("t") >= today }.take(7)
        for (i in 0 until 7) {
            val day = days.getOrNull(i)
            views.setViewVisibility(ROW_IDS[i], if (day == null) View.GONE else View.VISIBLE)
            if (day == null) continue

            views.setTextViewText(WEEK_DAY_IDS[i], s.dayLabel(day))
            views.setTextColor(
                WEEK_DAY_IDS[i],
                if (day.getLong("t") == today) ACCENT else TEXT_SOFT,
            )

            val items = day.optJSONArray("items") ?: JSONArray()
            val text = SpannableStringBuilder()
            for (k in 0 until items.length()) {
                val item = items.getJSONObject(k)
                if (text.isNotEmpty()) text.append("   ")
                val off = item.optBoolean("off")
                val start = text.length
                text.append(item.getString("time"))
                text.setSpan(StyleSpan(Typeface.BOLD), start, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                val label = item.optString("label")
                if (label.isNotEmpty()) {
                    val labelStart = text.length
                    text.append(" ").append(label)
                    text.setSpan(ForegroundColorSpan(MUTED), labelStart, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                }
                // Sonnerie exclue (jour férié, vacances, passée) : barrée
                if (off) {
                    text.setSpan(StrikethroughSpan(), start, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                    text.setSpan(ForegroundColorSpan(FAINT), start, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
                }
            }
            if (text.isEmpty()) {
                text.append(s.text("noAlarm"))
                text.setSpan(ForegroundColorSpan(FAINT), 0, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            }
            views.setTextViewText(WEEK_ITEMS_IDS[i], text)
        }
    }

    private fun launch(context: Context, uri: Uri?) =
        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, uri)

    /** Données enregistrées par l'app, lues une fois par mise à jour. */
    private class State(
        val texts: JSONObject,
        val next: JSONObject?,
        val week: List<JSONObject>,
        val vacation: JSONObject?,
    ) {
        fun text(key: String): String = texts.optString(key)

        fun dayLetter(i: Int): String =
            texts.optJSONArray("dayLetters")?.optString(i).orEmpty()

        /** « Aujourd'hui », « Demain » ou la date déjà formatée par l'app. */
        fun dayLabel(entry: JSONObject): String {
            val diff = daysFromToday(entry.getLong("t"))
            return when (diff) {
                0 -> text("today").ifEmpty { entry.getString("day") }
                1 -> text("tomorrow").ifEmpty { entry.getString("day") }
                else -> entry.getString("day")
            }
        }

        fun vacationBanner(): String? {
            val v = vacation ?: return null
            val now = System.currentTimeMillis()
            return if (now >= v.getLong("start")) {
                text("vacationOn").replace("{day}", v.getString("last"))
            } else {
                text("vacationPlanned")
                    .replace("{from}", v.getString("first"))
                    .replace("{to}", v.getString("last"))
            }
        }

        companion object {
            fun read(data: SharedPreferences): State {
                val now = System.currentTimeMillis()
                fun array(key: String): List<JSONObject> = try {
                    val a = JSONArray(data.getString(key, "[]"))
                    (0 until a.length()).map { a.getJSONObject(it) }
                } catch (e: Exception) {
                    emptyList()
                }
                val texts = try {
                    JSONObject(data.getString("texts", null) ?: "{}")
                } catch (e: Exception) {
                    JSONObject()
                }
                val vacation = try {
                    data.getString("vacation", null)?.let { JSONObject(it) }
                        ?.takeIf { it.getLong("end") > now }
                } catch (e: Exception) {
                    null
                }
                return State(
                    texts = texts,
                    next = array("entries").firstOrNull { it.getLong("t") > now },
                    week = array("week"),
                    vacation = vacation,
                )
            }
        }
    }

    companion object {
        private val NIGHT = Color.parseColor("#120B16")
        private val ACCENT = Color.parseColor("#FEA071")
        private val MUTED = Color.parseColor("#A898AE")
        private val FAINT = Color.parseColor("#6E6075")
        private val TEXT_SOFT = Color.parseColor("#D9FFFFFF")

        private val DAY_IDS = intArrayOf(
            R.id.widget_day_0, R.id.widget_day_1, R.id.widget_day_2, R.id.widget_day_3,
            R.id.widget_day_4, R.id.widget_day_5, R.id.widget_day_6,
        )
        private val ROW_IDS = intArrayOf(
            R.id.widget_week_row_0, R.id.widget_week_row_1, R.id.widget_week_row_2,
            R.id.widget_week_row_3, R.id.widget_week_row_4, R.id.widget_week_row_5,
            R.id.widget_week_row_6,
        )
        private val WEEK_DAY_IDS = intArrayOf(
            R.id.widget_week_day_0, R.id.widget_week_day_1, R.id.widget_week_day_2,
            R.id.widget_week_day_3, R.id.widget_week_day_4, R.id.widget_week_day_5,
            R.id.widget_week_day_6,
        )
        private val WEEK_ITEMS_IDS = intArrayOf(
            R.id.widget_week_items_0, R.id.widget_week_items_1, R.id.widget_week_items_2,
            R.id.widget_week_items_3, R.id.widget_week_items_4, R.id.widget_week_items_5,
            R.id.widget_week_items_6,
        )

        private fun startOfDay(millis: Long): Long = Calendar.getInstance().apply {
            timeInMillis = millis
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis

        /** Écart en jours calendaires (DST compris) entre aujourd'hui et [millis]. */
        private fun daysFromToday(millis: Long): Int {
            val a = Calendar.getInstance()
            val b = Calendar.getInstance().apply { timeInMillis = millis }
            var diff = 0
            val cursor = a.clone() as Calendar
            cursor.timeInMillis = startOfDay(a.timeInMillis)
            val target = startOfDay(b.timeInMillis)
            while (cursor.timeInMillis < target && diff < 400) {
                cursor.add(Calendar.DAY_OF_YEAR, 1)
                diff++
            }
            return if (cursor.timeInMillis == target) diff else -1
        }
    }
}
