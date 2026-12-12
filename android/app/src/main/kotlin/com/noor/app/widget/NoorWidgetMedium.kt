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
import androidx.glance.layout.fillMaxHeight
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.height
import androidx.glance.layout.padding
import androidx.glance.layout.size
import androidx.glance.layout.width
import androidx.glance.text.FontFamily
import androidx.glance.text.FontStyle
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import androidx.glance.unit.ColorProvider
import com.noor.app.MainActivity
import com.noor.app.R

class NoorWidgetMedium : GlanceAppWidget() {
    override suspend fun provideGlance(context: Context, id: GlanceId) {
        val data = WidgetDataLoader.load(context, isMedium = true)
        provideContent {
            NoorMediumContent(data)
        }
    }
}

class NoorWidgetMediumReceiver : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = NoorWidgetMedium()
}

@Composable
private fun NoorMediumContent(data: NoorWidgetData) {
    val theme = data.theme

    Box(
        modifier = GlanceModifier
            .fillMaxSize()
            .cornerRadius(23.dp)
            .clickable(actionStartActivity<MainActivity>()),
        contentAlignment = Alignment.Center,
    ) {
        if (data.hasMoment && data.bitmap != null) {
            if (data.caption.isEmpty()) {
                // Pure frameless edge-to-edge 23dp rounded photo + bottom-right translucent time pill.
                Image(
                    provider = ImageProvider(data.bitmap),
                    contentDescription = "Moment from ${data.senderName}",
                    contentScale = ContentScale.Crop,
                    modifier = GlanceModifier.fillMaxSize(),
                )
                if (data.timeAgo.isNotEmpty()) {
                    Column(
                        modifier = GlanceModifier
                            .fillMaxSize()
                            .padding(10.dp),
                        verticalAlignment = Alignment.Bottom,
                        horizontalAlignment = Alignment.End,
                    ) {
                        Box(
                            modifier = GlanceModifier
                                .cornerRadius(14.dp)
                                .background(ColorProvider(theme.timePillBg))
                                .padding(horizontal = 9.dp, vertical = 4.dp),
                        ) {
                            Text(
                                text = "${data.senderName} · ${data.timeAgo}",
                                maxLines = 1,
                                style = TextStyle(
                                    color = ColorProvider(Color.White),
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Medium,
                                ),
                            )
                        }
                    }
                }
            } else {
                // Frameless 23dp photo on left + soft cream text bubble on right.
                Image(
                    provider = ImageProvider(data.backgroundCardBitmap),
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = GlanceModifier.fillMaxSize(),
                )
                Row(
                    modifier = GlanceModifier
                        .fillMaxSize()
                        .padding(10.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Box(
                        modifier = GlanceModifier
                            .size(128.dp)
                            .cornerRadius(23.dp),
                        contentAlignment = Alignment.BottomEnd,
                    ) {
                        Image(
                            provider = ImageProvider(data.bitmap),
                            contentDescription = data.caption,
                            contentScale = ContentScale.Crop,
                            modifier = GlanceModifier.fillMaxSize(),
                        )
                        if (data.timeAgo.isNotEmpty()) {
                            Box(
                                modifier = GlanceModifier
                                    .padding(6.dp)
                                    .cornerRadius(12.dp)
                                    .background(ColorProvider(theme.timePillBg))
                                    .padding(horizontal = 7.dp, vertical = 3.dp),
                            ) {
                                Text(
                                    text = data.timeAgo,
                                    maxLines = 1,
                                    style = TextStyle(
                                        color = ColorProvider(Color.White),
                                        fontSize = 9.sp,
                                        fontWeight = FontWeight.Medium,
                                    ),
                                )
                            }
                        }
                    }
                    Spacer(modifier = GlanceModifier.width(10.dp))
                    Box(
                        modifier = GlanceModifier
                            .defaultWeight()
                            .cornerRadius(23.dp)
                            .background(ColorProvider(theme.receivedBubble))
                            .padding(horizontal = 14.dp, vertical = 10.dp),
                    ) {
                        Column(modifier = GlanceModifier.fillMaxWidth()) {
                            Text(
                                text = data.senderName,
                                maxLines = 1,
                                style = TextStyle(
                                    color = ColorProvider(theme.highlightRed),
                                    fontSize = 11.sp,
                                    fontWeight = FontWeight.Bold,
                                ),
                            )
                            Spacer(modifier = GlanceModifier.height(3.dp))
                            Text(
                                text = data.caption,
                                maxLines = 3,
                                style = TextStyle(
                                    color = ColorProvider(theme.textPrimary),
                                    fontSize = 14.sp,
                                ),
                            )
                        }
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
                        .cornerRadius(23.dp)
                        .background(ColorProvider(theme.receivedBubble))
                        .padding(horizontal = 14.dp, vertical = 10.dp),
                ) {
                    Column {
                        Text(
                            text = data.caption,
                            maxLines = 3,
                            style = TextStyle(
                                color = ColorProvider(theme.textPrimary),
                                fontSize = 15.sp,
                            ),
                        )
                        Spacer(modifier = GlanceModifier.height(4.dp))
                        Text(
                            text = "${data.senderName}${if (data.timeAgo.isNotEmpty()) " · ${data.timeAgo}" else ""}",
                            maxLines = 1,
                            style = TextStyle(
                                color = ColorProvider(theme.highlightRed),
                                fontSize = 11.sp,
                                fontWeight = FontWeight.Medium,
                            ),
                        )
                    }
                }
            }
        } else {
            Image(
                provider = ImageProvider(data.backgroundCardBitmap),
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = GlanceModifier.fillMaxSize(),
            )
            Row(
                modifier = GlanceModifier
                    .fillMaxSize()
                    .padding(18.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Image(
                    provider = ImageProvider(R.drawable.noor_widget_placeholder_emblem),
                    contentDescription = null,
                    modifier = GlanceModifier.size(44.dp),
                )
                Spacer(modifier = GlanceModifier.width(14.dp))
                Column(modifier = GlanceModifier.defaultWeight()) {
                    Text(
                        text = "Noor",
                        style = TextStyle(
                            color = ColorProvider(theme.textPrimary),
                            fontSize = 20.sp,
                            fontFamily = FontFamily.Serif,
                            fontStyle = FontStyle.Italic,
                            fontWeight = FontWeight.Bold,
                        ),
                    )
                    Spacer(modifier = GlanceModifier.height(2.dp))
                    Text(
                        text = "Your partner's latest moment will appear here.",
                        maxLines = 2,
                        style = TextStyle(
                            color = ColorProvider(theme.textSecondary),
                            fontSize = 12.sp,
                        ),
                    )
                }
            }
        }
    }
}
