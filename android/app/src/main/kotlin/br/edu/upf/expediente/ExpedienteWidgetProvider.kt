package br.edu.upf.expediente

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Widget da tela inicial: status, cronômetro da jornada, fechamento/intervalo e a hora (TextClock).
 *
 * O Dart grava os dados como texto (ver lib/servicos/widget_tela_inicial.dart). O cronômetro é
 * nativo: o Android o atualiza a cada segundo sem acordar o app.
 */
class ExpedienteWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val titulo = widgetData.getString("titulo", null) ?: "Expediente"
        val detalhe = widgetData.getString("detalhe", null) ?: "Toque para registrar o ponto"
        val trabalhadoMs = widgetData.getString("trabalhadoMs", null)?.toLongOrNull() ?: 0L
        val contando = widgetData.getString("contando", null) == "true"
        val salvoEmMs = widgetData.getString("salvoEmMs", null)?.toLongOrNull() ?: System.currentTimeMillis()

        // Tempo trabalhado agora = o salvo + o que passou desde então (se o cronômetro está andando).
        val decorrido = if (contando) (System.currentTimeMillis() - salvoEmMs).coerceAtLeast(0L) else 0L
        val base = SystemClock.elapsedRealtime() - (trabalhadoMs + decorrido)

        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.expediente_widget).apply {
                setTextViewText(R.id.widget_titulo, titulo)
                setTextViewText(R.id.widget_detalhe, detalhe)
                if (contando) {
                    // Trabalhando: o cronômetro nativo anda sozinho, sem acordar o app.
                    setChronometer(R.id.widget_cronometro, base, null, true)
                    setViewVisibility(R.id.widget_cronometro, View.VISIBLE)
                    setViewVisibility(R.id.widget_tempo, View.GONE)
                } else {
                    // Parado (intervalo, fim do dia): texto fixo. Um Chronometer parado mostraria o
                    // tempo desde que o widget foi desenhado, e não o tempo trabalhado.
                    setChronometer(R.id.widget_cronometro, base, null, false)
                    setViewVisibility(R.id.widget_cronometro, View.GONE)
                    setViewVisibility(R.id.widget_tempo, View.VISIBLE)
                    setTextViewText(R.id.widget_tempo, formatarDuracao(trabalhadoMs))
                }
                // Toque abre o app direto na tela de registrar ponto.
                setOnClickPendingIntent(
                    R.id.widget_raiz,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse("expediente://registrar")),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    /** 3h05min07s → "3:05:07", como o cronômetro do app. */
    private fun formatarDuracao(ms: Long): String {
        val total = (ms / 1000).coerceAtLeast(0L)
        return "%d:%02d:%02d".format(total / 3600, (total % 3600) / 60, total % 60)
    }
}
