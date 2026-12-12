package com.noor.app.widget

import android.content.Context
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.Image
import androidx.glance.ImageProvider
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import androidx.glance.appwidget.cornerRadius
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.ContentScale
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.text.FontFamily
import androidx.glance.text.FontStyle
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextAlign
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.noor.app.MainActivity
import com.noor.app.R

class NoorWidgetSmall : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val data = WidgetDataLoader.load(context, isMedium = false)
        provideContent {
            NoorSmallContent(data)
        }
    }
}

class NoorWidgetSmallReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = NoorWidgetSmall()
}

@Composable
private fun NoorSmallContent(data: NoorWidgetData) {
    val theme = data.theme

    Box(
        modifier = GlanceModifier
            .fillMaxSize()
            .cornerRadius(23.dp)
            .clickable(actionStartActivity<MainActivity>()),
        contentAlignment = Alignment.Center,
    ) {
        if (data.hasMoment && data.bitmap != null) {
            // Frameless, edge-to-edge 23dp rounded photo with zero outer border or padding.
            Image(
                provider = ImageProvider(data.bitmap),
                contentDescription = data.caption.ifEmpty { "Moment from ${data.senderName}" },
                contentScale = ContentScale.Crop,
                modifier = GlanceModifier.fillMaxSize(),
            )

            if (data.timeAgo.isNotEmpty()) {
                Column(
                    modifier = GlanceModifier
                        .fillMaxSize()
                        .padding(8.dp),
                    verticalAlignment = Alignment.Bottom,
                    horizontalAlignment = Alignment.End,
                ) {
                    Box(
                        modifier = GlanceModifier
                            .cornerRadius(14.dp)
                            .background(ColorProvider(theme.timePillBg))
                            .padding(horizontal = 8.dp, vertical = 4.dp),
                    ) {
                        Text(
                            text = data.timeAgo,
                            maxLines = 1,
                            style = TextStyle(
                                color = ColorProvider(Color.White),
                                fontSize = 10.sp,
                                fontWeight = FontWeight.Medium,
                            ),
                        )
                    }
                }
            }
        } else if (data.hasMoment && data.isTextOnly) {
            Image(
                provider = ImageProvider(data.backgroundCardBitmap),
                contentDescription = data.caption,
                contentScale = ContentScale.Crop,
                modifier = GlanceModifier.fillMaxSize(),
            )
            Column(
                modifier = GlanceModifier
                    .fillMaxSize()
                    .padding(12.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalAlignment = Alignment.Start,
            ) {
                Box(
                    modifier = GlanceModifier
                        .fillMaxWidth()
                        .cornerRadius(22.dp)
                        .background(ColorProvider(theme.receivedBubble))
                        .padding(horizontal = 14.dp, vertical = 10.dp),
                ) {
                    Column {
                        Text(
                            text = data.caption,
                            maxLines = 3,
                            style = TextStyle(
                                color = ColorProvider(theme.textPrimary),
                                fontSize = 13.sp,
                            ),
                        )
                        if (data.timeAgo.isNotEmpty()) {
                            Spacer(modifier = GlanceModifier.height(3.dp))
                            Text(
                                text = "${data.senderName} · ${data.timeAgo}",
                                maxLines = 1,
                                style = TextStyle(
                                    color = ColorProvider(theme.highlightRed),
                                    fontSize = 10.sp,
                                    fontWeight = FontWeight.Medium,
                                ),
                            )
                        }
                    }
                }
            }
        } else {
            Image(
                provider = ImageProvider(data.backgroundCardBitmap),
                contentDescription = "Noor widget waiting for first moment",
                contentScale = ContentScale.Crop,
                modifier = GlanceModifier.fillMaxSize(),
            )
            Column(
                modifier = GlanceModifier
                    .fillMaxSize()
                    .padding(14.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Image(
                    provider = ImageProvider(R.drawable.noor_widget_placeholder_emblem),
                    contentDescription = null,
                    modifier = GlanceModifier.size(34.dp),
                )
                Spacer(modifier = GlanceModifier.height(6.dp))
                Text(
                    text = "Noor",
                    style = TextStyle(
                        color = ColorProvider(theme.textPrimary),
                        fontSize = 17.sp,
                        fontFamily = FontFamily.Serif,
                        fontStyle = FontStyle.Italic,
                        fontWeight = FontWeight.Bold,
                    ),
                )
                Spacer(modifier = GlanceModifier.height(2.dp))
                Text(
                    text = "Waiting for a moment",
                    style = TextStyle(
                        color = ColorProvider(theme.textSecondary),
                        fontSize = 11.sp,
                        textAlign = TextAlign.Center,
                    ),
                )
            }
        }
    }
}
