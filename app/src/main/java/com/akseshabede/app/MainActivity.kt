package com.akseshabede.app

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.Toast
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.absoluteOffset
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import kotlinx.coroutines.launch

private const val PREFERENCES_NAME = "aksesha_bede"
private const val LAST_IMAGE_KEY = "last_image_index"
private const val SAVED_IMAGE_KEY = "saved_image_index"
private const val TELEGRAM_BOT_URL = "https://t.me/Axseshbot"
private const val STORY_DURATION_MILLIS = 5_000

internal enum class SubscriptionCodeStatus {
    EMPTY,
    TOO_LONG,
    WRONG_PREFIX,
    TOO_SHORT,
    INVALID_CHARACTERS,
    READY,
}

internal fun subscriptionCodeStatus(code: String): SubscriptionCodeStatus = when {
    code.isEmpty() -> SubscriptionCodeStatus.EMPTY
    code.length > 8 -> SubscriptionCodeStatus.TOO_LONG
    !code.startsWith("xs") -> SubscriptionCodeStatus.WRONG_PREFIX
    code.length < 8 -> SubscriptionCodeStatus.TOO_SHORT
    !code.drop(2).all { it in 'a'..'z' || it in '0'..'9' } ->
        SubscriptionCodeStatus.INVALID_CHARACTERS
    else -> SubscriptionCodeStatus.READY
}

private val storyImages = listOf(
    R.drawable.story_01,
    R.drawable.story_02,
    R.drawable.story_03,
    R.drawable.story_04,
    R.drawable.story_05,
    R.drawable.story_06,
    R.drawable.story_07,
    R.drawable.story_08,
    R.drawable.story_09,
    R.drawable.story_10,
    R.drawable.story_11,
    R.drawable.story_12,
    R.drawable.story_13,
    R.drawable.story_14,
    R.drawable.story_15,
    R.drawable.story_16,
    R.drawable.story_17,
    R.drawable.story_18,
    R.drawable.story_19,
    R.drawable.story_20,
    R.drawable.story_21,
    R.drawable.story_22,
)

private val storyPink = Color(0xFFFF39C7)
private val storyGold = Color(0xFFFFD26A)
private val storyBackground = Color(0xFF100612)

private data class ClickTarget(
    val left: Float,
    val top: Float,
    val width: Float,
    val height: Float,
    val label: String,
)

private data class HomeImage(
    val resourceId: Int,
    val description: String,
    val clickTargets: List<ClickTarget>,
)

private fun subscriptionTargets(
    top: Float,
    supportTop: Float,
    supportLeft: Float,
    supportWidth: Float,
) = listOf(
    ClickTarget(0.05f, top, 0.28f, 0.08f, "خرید اشتراک یک‌ماهه"),
    ClickTarget(0.36f, top, 0.28f, 0.08f, "خرید اشتراک سه‌ماهه"),
    ClickTarget(0.67f, top, 0.28f, 0.08f, "خرید اشتراک یک‌ساله"),
    ClickTarget(supportLeft, supportTop, supportWidth, 0.055f, "سفارش ویرایش یک عکس"),
)

private val homeImages = listOf(
    HomeImage(
        R.drawable.sample_01,
        "صفحهٔ اصلی عکسشا بده",
        subscriptionTargets(
            top = 0.71f,
            supportTop = 0.88f,
            supportLeft = 0.50f,
            supportWidth = 0.40f,
        ),
    ),
    HomeImage(
        R.drawable.sample_02,
        "صفحهٔ اصلی عکسشا بده",
        subscriptionTargets(
            top = 0.735f,
            supportTop = 0.89f,
            supportLeft = 0.59f,
            supportWidth = 0.36f,
        ),
    ),
    HomeImage(
        R.drawable.sample_03,
        "صفحهٔ اصلی عکسشا بده",
        subscriptionTargets(
            top = 0.755f,
            supportTop = 0.90f,
            supportLeft = 0.58f,
            supportWidth = 0.37f,
        ),
    ),
)

class MainActivity : ComponentActivity() {
    private var selectedImageIndex = 0

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        hideSystemBars()

        val preferences = getSharedPreferences(PREFERENCES_NAME, MODE_PRIVATE)
        selectedImageIndex = savedInstanceState?.getInt(SAVED_IMAGE_KEY)
            ?: ((preferences.getInt(LAST_IMAGE_KEY, -1) + 1) % homeImages.size)
        preferences.edit().putInt(LAST_IMAGE_KEY, selectedImageIndex).apply()

        setContent {
            MaterialTheme {
                var showStories by rememberSaveable { mutableStateOf(false) }
                if (showStories) {
                    SubscriptionStoriesScreen(onBack = { showStories = false })
                } else {
                    HomeScreenshotScreen(
                        imageIndex = selectedImageIndex,
                        onOpenStories = { showStories = true },
                    )
                }
            }
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        outState.putInt(SAVED_IMAGE_KEY, selectedImageIndex)
        super.onSaveInstanceState(outState)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideSystemBars()
    }

    @Suppress("DEPRECATION")
    private fun hideSystemBars() {
        window.decorView.systemUiVisibility =
            View.SYSTEM_UI_FLAG_FULLSCREEN or
                View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
    }
}

@Composable
private fun HomeScreenshotScreen(imageIndex: Int, onOpenStories: () -> Unit) {
    val context = LocalContext.current
    val image = homeImages[imageIndex]

    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Ltr) {
        BoxWithConstraints(
            modifier = Modifier
                .fillMaxSize()
                .background(Color.Black),
        ) {
            Image(
                painter = painterResource(image.resourceId),
                contentDescription = image.description,
                modifier = Modifier.fillMaxSize(),
                contentScale = ContentScale.FillBounds,
            )
            image.clickTargets.forEach { target ->
                ClickableImageArea(
                    target = target,
                    screenWidth = maxWidth,
                    screenHeight = maxHeight,
                ) {
                    openTelegram(context)
                }
            }
            Box(
                modifier = Modifier
                    .align(Alignment.TopEnd)
                    .padding(top = 18.dp, end = 12.dp)
                    .border(1.dp, storyPink.copy(alpha = 0.9f), RoundedCornerShape(24.dp))
                    .background(Color(0xE61A071C), RoundedCornerShape(24.dp))
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                        role = Role.Button,
                        onClickLabel = "وارد کردن کد اشتراک",
                        onClick = onOpenStories,
                    )
                    .padding(horizontal = 14.dp, vertical = 10.dp),
            ) {
                Text(
                    text = "وارد کردن کد اشتراک",
                    color = Color.White,
                    fontSize = 12.sp,
                    fontWeight = FontWeight.Bold,
                )
            }
        }
    }
}

@Composable
private fun SubscriptionStoriesScreen(onBack: () -> Unit) {
    BackHandler(onBack = onBack)
    CompositionLocalProvider(LocalLayoutDirection provides LayoutDirection.Rtl) {
        Column(
            modifier = Modifier
                .fillMaxSize()
                .background(storyBackground),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 18.dp, vertical = 6.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween,
            ) {
                Text(
                    text = "بازگشت",
                    color = storyPink,
                    fontSize = 14.sp,
                    fontWeight = FontWeight.SemiBold,
                    modifier = Modifier.clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                        onClick = onBack,
                    ),
                )
                Text(
                    text = "کد اشتراک و استوری‌ها",
                    color = Color.White,
                    fontSize = 18.sp,
                    fontWeight = FontWeight.Bold,
                )
                Spacer(Modifier.width(42.dp))
            }
            SubscriptionCodeEntry()
            Spacer(Modifier.height(10.dp))
            StoryBanner(modifier = Modifier.weight(1f))
        }
    }
}

@Composable
private fun SubscriptionCodeEntry() {
    val context = LocalContext.current
    var code by rememberSaveable { mutableStateOf("") }
    var isChecking by remember { mutableStateOf(false) }
    var resultMessage by remember { mutableStateOf<String?>(null) }
    var resultTitle by remember { mutableStateOf("وضعیت بررسی کد") }
    val scope = rememberCoroutineScope()
    val codeStatus = subscriptionCodeStatus(code)
    val codeError = when (codeStatus) {
        SubscriptionCodeStatus.EMPTY -> null
        SubscriptionCodeStatus.TOO_LONG -> "کد اشتراک باید دقیقاً ۸ نویسه باشد."
        SubscriptionCodeStatus.WRONG_PREFIX -> "کد اشتراک باید با حروف کوچک xs شروع شود."
        SubscriptionCodeStatus.TOO_SHORT -> "برای بررسی، ۸ نویسه کامل وارد کنید."
        SubscriptionCodeStatus.INVALID_CHARACTERS -> "۶ نویسهٔ بعد از xs باید فقط شامل حروف کوچک انگلیسی یا عدد باشند."
        SubscriptionCodeStatus.READY -> null
    }
    val isCodeReady = codeStatus == SubscriptionCodeStatus.READY

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 4.dp)
            .border(1.dp, storyPink.copy(alpha = 0.45f), RoundedCornerShape(24.dp))
            .background(Color(0xFF210D27), RoundedCornerShape(24.dp))
            .padding(horizontal = 14.dp, vertical = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            Text(
                text = "کد اشتراکت رو وارد کن",
                color = Color.White,
                fontSize = 15.sp,
                fontWeight = FontWeight.Bold,
            )
            Text(
                text = "۸ نویسه • شروع با xs",
                color = storyGold,
                fontSize = 11.sp,
            )
        }
        Spacer(Modifier.height(6.dp))
        OutlinedTextField(
            value = code,
            onValueChange = { code = it },
            modifier = Modifier.fillMaxWidth(),
            singleLine = true,
            placeholder = {
                Text("مثلاً xs123456", color = Color(0xFFBBA9BE))
            },
            shape = RoundedCornerShape(16.dp),
            colors = OutlinedTextFieldDefaults.colors(
                focusedTextColor = Color.White,
                unfocusedTextColor = Color.White,
                focusedBorderColor = storyPink,
                unfocusedBorderColor = Color(0xFF765276),
                cursorColor = storyPink,
                focusedContainerColor = Color(0xFF160A1A),
                unfocusedContainerColor = Color(0xFF160A1A),
                errorBorderColor = Color(0xFFFF7185),
                errorLabelColor = Color(0xFFFF9AAA),
            ),
            isError = codeError != null,
            supportingText = {
                Text(
                    text = codeError ?: "کد باید با xs شروع شود و دقیقاً ۸ نویسه باشد.",
                    color = if (codeError != null) Color(0xFFFF9AAA) else Color(0xFFBBA9BE),
                    fontSize = 10.sp,
                )
            },
        )
        Spacer(Modifier.height(4.dp))
        Button(
            onClick = {
                if (!hasInternetConnection(context)) {
                    resultTitle = "اتصال اینترنت"
                    resultMessage =
                        "به اینترنت دسترسی ندارید. وای‌فای یا دادهٔ همراه را روشن کنید و دوباره تلاش کنید."
                } else {
                    scope.launch {
                        resultMessage = null
                        isChecking = true
                        try {
                            when (verifySubscriptionCode(code)) {
                                SubscriptionVerificationResult.ACTIVATED -> {
                                    resultTitle = "اشتراک فعال شد"
                                    resultMessage =
                                        "کد اشتراک با موفقیت فعال شد. این کد فقط یک‌بار قابل استفاده است."
                                }
                                SubscriptionVerificationResult.INVALID -> {
                                    resultTitle = "کد نامعتبر"
                                    resultMessage =
                                        "کد واردشده نامعتبر است یا قبلاً استفاده شده است. اگر از صحت کد مطمئن هستید، با پشتیبانی تماس بگیرید."
                                }
                                SubscriptionVerificationResult.RATE_LIMITED -> {
                                    resultTitle = "تلاش‌های زیاد"
                                    resultMessage =
                                        "تعداد دفعات بررسی از حد مجاز بیشتر شده است. کمی بعد دوباره تلاش کنید."
                                }
                                SubscriptionVerificationResult.NETWORK_ERROR -> {
                                    resultTitle = "ارتباط با سرور برقرار نشد"
                                    resultMessage =
                                        "اینترنت در دسترس است، اما ارتباط با سامانهٔ اشتراک برقرار نشد. کمی بعد دوباره تلاش کنید."
                                }
                                SubscriptionVerificationResult.SERVICE_ERROR -> {
                                    resultTitle = "خطا در بررسی کد"
                                    resultMessage =
                                        "سامانهٔ اشتراک موقتاً پاسخ‌گو نیست. کمی بعد دوباره تلاش کنید یا با پشتیبانی تماس بگیرید."
                                }
                                SubscriptionVerificationResult.NOT_CONFIGURED -> {
                                    resultTitle = "سرویس اشتراک در دسترس نیست"
                                    resultMessage =
                                        "تنظیمات اتصال برنامه کامل نیست. لطفاً با پشتیبانی تماس بگیرید."
                                }
                            }
                        } finally {
                            isChecking = false
                        }
                    }
                }
            },
            modifier = Modifier.fillMaxWidth(),
            enabled = isCodeReady && !isChecking,
            shape = RoundedCornerShape(14.dp),
            colors = ButtonDefaults.buttonColors(
                containerColor = storyPink,
                contentColor = Color(0xFF250A22),
                disabledContainerColor = Color(0xFF51334E),
                disabledContentColor = Color(0xFFBBA9BE),
            ),
        ) {
            Text("بررسی کد اشتراک", fontWeight = FontWeight.Bold)
        }
    }

    if (isChecking) {
        Dialog(onDismissRequest = {}) {
            Surface(
                shape = RoundedCornerShape(24.dp),
                color = Color(0xFF210D27),
            ) {
                Row(
                    modifier = Modifier.padding(24.dp),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(16.dp),
                ) {
                    CircularProgressIndicator(color = storyPink)
                    Text(
                        text = "لطفاً چند لحظه صبر کنید...",
                        color = Color.White,
                        fontWeight = FontWeight.SemiBold,
                    )
                }
            }
        }
    }

    resultMessage?.let { message ->
        AlertDialog(
            onDismissRequest = { resultMessage = null },
            title = {
                Text(text = resultTitle, fontWeight = FontWeight.Bold)
            },
            text = { Text(message, textAlign = TextAlign.Right) },
            confirmButton = {
                Button(onClick = { resultMessage = null }) {
                    Text("متوجه شدم")
                }
            },
            dismissButton = {
                TextButton(
                    onClick = {
                        resultMessage = null
                        openTelegram(context)
                    },
                ) {
                    Text("تماس با پشتیبانی")
                }
            },
        )
    }
}

@Composable
private fun StoryBanner(modifier: Modifier = Modifier) {
    val pagerState = rememberPagerState(pageCount = { storyImages.size })
    val scope = rememberCoroutineScope()
    var isPaused by remember { mutableStateOf(false) }
    var progressPage by remember { mutableIntStateOf(0) }
    val progress = remember { Animatable(0f) }

    LaunchedEffect(pagerState.currentPage, isPaused) {
        if (progressPage != pagerState.currentPage) {
            progress.snapTo(0f)
            progressPage = pagerState.currentPage
        }
        if (!isPaused) {
            val remainingMillis =
                (STORY_DURATION_MILLIS * (1f - progress.value)).toInt().coerceAtLeast(1)
            progress.animateTo(1f, tween(remainingMillis))
            pagerState.scrollToPage((pagerState.currentPage + 1) % storyImages.size)
        }
    }

    Column(
        modifier = modifier.fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            text = "ایده‌های جذاب برای عکس تو",
            color = storyGold,
            fontSize = 17.sp,
            fontWeight = FontWeight.Bold,
            modifier = Modifier.padding(vertical = 6.dp),
        )
        HorizontalPager(
            state = pagerState,
            modifier = Modifier
                .weight(1f)
                .fillMaxWidth(),
            pageSpacing = 0.dp,
        ) { page ->
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .clip(RoundedCornerShape(24.dp))
                    .border(1.dp, storyPink.copy(alpha = 0.65f), RoundedCornerShape(24.dp))
                    .pointerInput(pagerState, page) {
                        detectTapGestures(
                            onPress = {
                                isPaused = true
                                tryAwaitRelease()
                                isPaused = false
                            },
                            onTap = { position ->
                                scope.launch {
                                    val targetPage = if (position.x < size.width / 2f) {
                                        (pagerState.currentPage - 1).coerceAtLeast(0)
                                    } else {
                                        (pagerState.currentPage + 1) % storyImages.size
                                    }
                                    pagerState.scrollToPage(targetPage)
                                }
                            },
                        )
                    },
            ) {
                Image(
                    painter = painterResource(storyImages[page]),
                    contentDescription = "استوری ایدهٔ ویرایش عکس ${page + 1}",
                    modifier = Modifier.fillMaxSize(),
                    contentScale = ContentScale.Crop,
                )
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .background(Color.Black.copy(alpha = 0.48f)),
                )
                Image(
                    painter = painterResource(storyImages[page]),
                    contentDescription = null,
                    modifier = Modifier.fillMaxSize(),
                    contentScale = ContentScale.Fit,
                )
                Row(
                    modifier = Modifier
                        .align(Alignment.TopCenter)
                        .fillMaxWidth()
                        .padding(horizontal = 12.dp, vertical = 12.dp),
                    horizontalArrangement = Arrangement.spacedBy(3.dp),
                ) {
                    storyImages.indices.forEach { index ->
                        val segmentProgress = when {
                            index < pagerState.currentPage -> 1f
                            index > pagerState.currentPage -> 0f
                            else -> progress.value
                        }
                        Box(
                            modifier = Modifier
                                .weight(1f)
                                .height(3.dp)
                                .background(Color.White.copy(alpha = 0.35f), RoundedCornerShape(4.dp)),
                        ) {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth(segmentProgress)
                                    .height(3.dp)
                                    .background(storyPink, RoundedCornerShape(4.dp)),
                            )
                        }
                    }
                }
            }
        }
        Text(
            text = "${pagerState.currentPage + 1} از ${storyImages.size}  •  سوایپ کن یا برای مکث نگه دار",
            color = Color(0xFFD8C5DC),
            fontSize = 11.sp,
            modifier = Modifier.padding(top = 5.dp),
        )
        Text(
            text = "با خرید اشتراک، به بهشت قابلیت‌های ویرایش عکس وصل می‌شین ✨",
            color = Color(0xFFF7D8F3),
            fontSize = 13.sp,
            fontWeight = FontWeight.SemiBold,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(top = 4.dp, bottom = 8.dp),
        )
        Text(
            text = "فیلترهای حرفه‌ای  •  استایل‌های متنوع  •  ویرایش آسان",
            color = Color(0xFFFFD8F5),
            fontSize = 11.sp,
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(bottom = 6.dp),
        )
    }
}

internal fun hasValidatedInternet(internetCapability: Boolean, validated: Boolean): Boolean =
    internetCapability && validated

private fun hasInternetConnection(context: Context): Boolean {
    val connectivityManager =
        context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            ?: return false
    val network = connectivityManager.activeNetwork ?: return false
    val capabilities = connectivityManager.getNetworkCapabilities(network) ?: return false
    return hasValidatedInternet(
        internetCapability = capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET),
        validated = capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED),
    )
}

@Composable
private fun ClickableImageArea(
    target: ClickTarget,
    screenWidth: Dp,
    screenHeight: Dp,
    onClick: () -> Unit,
) {
    Box(
        modifier = Modifier
            .absoluteOffset(
                x = screenWidth * target.left,
                y = screenHeight * target.top,
            )
            .size(
                width = screenWidth * target.width,
                height = screenHeight * target.height,
            )
            .clickable(
                interactionSource = remember { MutableInteractionSource() },
                indication = null,
                role = Role.Button,
                onClickLabel = target.label,
                onClick = onClick,
            ),
    )
}

private fun openTelegram(context: Context) {
    if (TELEGRAM_BOT_URL.isBlank()) {
        Toast.makeText(
            context,
            "آدرس ربات تلگرام هنوز تنظیم نشده است.",
            Toast.LENGTH_LONG,
        ).show()
        return
    }

    try {
        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(TELEGRAM_BOT_URL)))
    } catch (_: ActivityNotFoundException) {
        Toast.makeText(
            context,
            "امکان باز کردن ربات تلگرام وجود ندارد.",
            Toast.LENGTH_LONG,
        ).show()
    }
}
