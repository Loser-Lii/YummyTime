import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { resourceManager } from '@kit.LocalizationKit';
import { common } from '@kit.AbilityKit';
import { common2D, drawing } from '@kit.ArkGraphics2D';

const MARKER_SIZE = 56; // 标记图标尺寸 (px)

// 分类 → media 资源映射
const CATEGORY_RES_MAP: Record<string, Resource> = {
  '正餐': $r('app.media.category_meal'),
  '小吃': $r('app.media.category_snack'),
  '饮品': $r('app.media.category_drink'),
  '甜品': $r('app.media.category_dessert'),
  '夜宵': $r('app.media.category_night'),
};

/**
 * 从本地图片路径生成地图标记用的小缩略图
 * 返回 PixelMap 可直接作为 MarkerOptions.icon 使用
 */
export async function createMarkerThumbnail(filePath: string): Promise<image.PixelMap | null> {
  try {
    if (!filePath || filePath.trim() === '') {
      return null;
    }
    let file = fs.openSync(filePath, fs.OpenMode.READ_ONLY);
    let buf = new ArrayBuffer(fs.statSync(filePath).size);
    fs.readSync(file.fd, buf);
    fs.closeSync(file);

    let imageSource = image.createImageSource(buf);
    let decodeOpts: image.DecodingOptions = {
      desiredSize: { width: MARKER_SIZE, height: MARKER_SIZE },
      desiredPixelFormat: image.PixelMapFormat.RGBA_8888
    };
    let pixelMap = await imageSource.createPixelMap(decodeOpts);
    imageSource.release();
    return pixelMap;
  } catch (e) {
    console.error('[MarkerThumbnail] failed:', filePath, JSON.stringify(e));
    return null;
  }
}

/**
 * 从 base/media 加载分类图标并生成指定尺寸的 PixelMap
 * @param context UIAbilityContext
 * @param category 分类名称（正餐/小吃/饮品/甜品/夜宵）
 * @param size 期望的图标尺寸（px），默认 56
 */
export async function loadCategoryIcon(
  context: common.UIAbilityContext,
  category: string,
  size: number = 56
): Promise<image.PixelMap | null> {
  try {
    const res = CATEGORY_RES_MAP[category];
    if (!res) {
      console.error('[loadCategoryIcon] unknown category:', category);
      return null;
    }
    const resMgr: resourceManager.ResourceManager = context.resourceManager;
    // 从 base/media 读取分类图标
    const mediaData: Uint8Array = await resMgr.getMediaContent(res.id);
    const buf = mediaData.buffer as ArrayBuffer;
    const imageSource = image.createImageSource(buf);
    const decodeOpts: image.DecodingOptions = {
      desiredSize: { width: size, height: size },
      desiredPixelFormat: image.PixelMapFormat.BGRA_8888
    };
    const pixelMap = await imageSource.createPixelMap(decodeOpts);
    imageSource.release();
    return pixelMap;
  } catch (e) {
    console.error('[loadCategoryIcon] failed:', category, JSON.stringify(e));
    return null;
  }
}

// ── 气泡 Pin 基准尺寸（以此为 1× 等比缩放） ──
const BASE_W = 120;
const BASE_H = 56;
const BASE_BODY_H = 44;
const BASE_CORNER_R = 12;
const BASE_CIRCLE_CX = 26;
const BASE_CIRCLE_CY = 22;
const BASE_CIRCLE_R = 15;
const BASE_TAIL_LEFT = 52;
const BASE_TAIL_RIGHT = 68;
const BASE_TAIL_TIP = 60;
const BASE_TEXT_X = 46;
const BASE_TEXT_Y = 28;
const BASE_FONT_SIZE = 20;
const BASE_ICON_SIZE = 24; // 分类图标基准尺寸

const COLOR_ORANGE_R = 66;   // BGRA buffer: Canvas 写 R→buf[0] 即 B 通道，需反置
const COLOR_ORANGE_G = 113;
const COLOR_ORANGE_B = 235;
const COLOR_WHITE_R = 255;
const COLOR_WHITE_G = 255;
const COLOR_WHITE_B = 255;

// ── 定位箭头图标常量 ──
const ARROW_W = 48;
const ARROW_H = 56;
const ARROW_CIRCLE_CX = 24;
const ARROW_CIRCLE_CY = 42;
const ARROW_CIRCLE_R = 10;
const ARROW_CIRCLE_R_OUTER = 12; // 白色边框外圈
const ARROW_CONE_TOP = 8;   // 锥形尖端 Y
const ARROW_CONE_LEFT = 16;  // 锥形左侧 X
const ARROW_CONE_RIGHT = 32; // 锥形右侧 X
const ARROW_CONE_BASE_Y = 34; // 锥形底部 Y
const COLOR_BLUE_R = 66;
const COLOR_BLUE_G = 133;
const COLOR_BLUE_B = 244;  // #4285F4

/**
 * 生成气泡 Pin 图标（PixelMap），支持根据 size 等比缩放
 * @param score 评分数字
 * @param size  期望宽度 (px)，默认 150
 * @param categoryIcon 分类图标 PixelMap，绘制在橙色圆之上
 */
export async function createBubblePinIcon(
  score: number,
  size: number = 150,
  categoryIcon?: image.PixelMap
): Promise<image.PixelMap | null> {
  try {
    const scale = size / BASE_W;
    const w = Math.round(BASE_W * scale);
    const h = Math.round(BASE_H * scale);
    const bodyH = Math.round(BASE_BODY_H * scale);
    const cornerR = Math.max(2, Math.round(BASE_CORNER_R * scale));
    const circleCx = Math.round(BASE_CIRCLE_CX * scale);
    const circleCy = Math.round(BASE_CIRCLE_CY * scale);
    const circleR = Math.max(3, Math.round(BASE_CIRCLE_R * scale));
    const tailL = Math.round(BASE_TAIL_LEFT * scale);
    const tailR = Math.round(BASE_TAIL_RIGHT * scale);
    const tailT = Math.round(BASE_TAIL_TIP * scale);
    const textX = Math.round(BASE_TEXT_X * scale);
    const textY = Math.round(BASE_TEXT_Y * scale);
    const fontSize = Math.max(8, Math.round(BASE_FONT_SIZE * scale));

    // 创建空白 PixelMap（透明背景）
    const colorBuf = new ArrayBuffer(w * h * 4);
    const opts: image.InitializationOptions = {
      editable: true,
      pixelFormat: image.PixelMapFormat.BGRA_8888,
      size: { width: w, height: h }
    };
    const pixelMap = await image.createPixelMap(colorBuf, opts);

    // 创建 drawing Canvas
    const canvas = new drawing.Canvas(pixelMap);

    // ── 白色尾巴（三角形） ──
    const tailPath = new drawing.Path();
    tailPath.moveTo(tailL, bodyH);
    tailPath.lineTo(tailR, bodyH);
    tailPath.lineTo(tailT, h);
    tailPath.close();
    const whiteBrush = new drawing.Brush();
    whiteBrush.setColor({ alpha: 255, red: COLOR_WHITE_R, green: COLOR_WHITE_G, blue: COLOR_WHITE_B });
    whiteBrush.setAntiAlias(true);
    canvas.attachBrush(whiteBrush);
    canvas.drawPath(tailPath);

    // ── 白色气泡主体（圆角矩形） ──
    const bodyRect: common2D.Rect = { left: 0, top: 0, right: w, bottom: bodyH };
    const rrect = new drawing.RoundRect(bodyRect, cornerR, cornerR);
    canvas.drawRoundRect(rrect);

    // ── 橙色实心圆 ──
    const orangeBrush = new drawing.Brush();
    orangeBrush.setColor({ alpha: 255, red: COLOR_ORANGE_R, green: COLOR_ORANGE_G, blue: COLOR_ORANGE_B });
    orangeBrush.setAntiAlias(true);
    canvas.attachBrush(orangeBrush);
    canvas.drawCircle(circleCx, circleCy, circleR);

    // ── 分类图标（alpha 混合合成到橙色圆之上） ──
    if (categoryIcon) {
      try {
        const iconInfo = categoryIcon.getImageInfoSync();
        const iconW = iconInfo.size.width;
        const iconH = iconInfo.size.height;
        const iconX = Math.round(circleCx - iconW / 2);
        const iconY = Math.round(circleCy - iconH / 2);

        // 读取整个气泡和图标像素（均为 BGRA_8888）
        const bubbleBuf = new ArrayBuffer(w * h * 4);
        pixelMap.readPixelsToBufferSync(bubbleBuf);
        const bp = new Uint8Array(bubbleBuf);

        const iconBuf = new ArrayBuffer(iconW * iconH * 4);
        categoryIcon.readPixelsToBufferSync(iconBuf);
        const ip = new Uint8Array(iconBuf);

        // Alpha 混合：src_over 合成
        for (let y = 0; y < iconH; y++) {
          const by = iconY + y;
          if (by < 0 || by >= h) continue;

          for (let x = 0; x < iconW; x++) {
            const bx = iconX + x;
            if (bx < 0 || bx >= w) continue;

            const bi = (by * w + bx) * 4;  // 气泡像素索引 (BGRA)
            const ii = (y * iconW + x) * 4; // 图标像素索引 (BGRA)

            const a = ip[ii + 3] / 255;
            const ia = 1 - a;

            bp[bi]     = Math.round(ip[ii]     * a + bp[bi]     * ia); // B
            bp[bi + 1] = Math.round(ip[ii + 1] * a + bp[bi + 1] * ia); // G
            bp[bi + 2] = Math.round(ip[ii + 2] * a + bp[bi + 2] * ia); // R
            bp[bi + 3] = Math.round(255        * a + bp[bi + 3] * ia); // A
          }
        }

        // 回写整个气泡
        const area: image.PositionArea = {
          pixels: bubbleBuf,
          offset: 0,
          stride: w * 4,
          region: { size: { width: w, height: h }, x: 0, y: 0 }
        };
        pixelMap.writePixelsSync(area);
      } catch (e) {
        console.error('[createBubblePinIcon] draw icon failed:', JSON.stringify(e));
      }
    }

    // ── 评分文字 "xx分" ──
    const font = new drawing.Font();
    font.setSize(fontSize);
    const scoreText = score.toFixed(1) + '分';
    const textBlob = drawing.TextBlob.makeFromString(scoreText, font, drawing.TextEncoding.TEXT_ENCODING_UTF8);
    if (textBlob) {
      canvas.attachBrush(orangeBrush);
      canvas.drawTextBlob(textBlob, textX, textY);
    }

    return pixelMap;
  } catch (e) {
    console.error('[createBubblePinIcon] failed:', JSON.stringify(e));
    return null;
  }
}

/**
 * 生成定位箭头图标 —— 蓝色圆点 + 半透明方向锥形（箭头朝北，通过 Marker.rotation 控制朝向）
 * 尺寸 48×56，模仿 Google Maps 定位指示器风格
 */
export async function createLocationArrowIcon(): Promise<image.PixelMap | null> {
  try {
    const w = ARROW_W;
    const h = ARROW_H;

    // 创建空白 BGRA PixelMap
    const colorBuf = new ArrayBuffer(w * h * 4);
    const opts: image.InitializationOptions = {
      editable: true,
      pixelFormat: image.PixelMapFormat.BGRA_8888,
      size: { width: w, height: h }
    };
    const pixelMap = await image.createPixelMap(colorBuf, opts);
    const canvas = new drawing.Canvas(pixelMap);

    // ── 方向锥形（半透明蓝色，圆形底部融合到圆点中） ──
    const conePath = new drawing.Path();
    conePath.moveTo(ARROW_CONE_LEFT, ARROW_CONE_BASE_Y);
    conePath.lineTo(ARROW_CONE_TOP, 0); // 额外延长到顶，形成完整锥形
    conePath.lineTo(ARROW_CONE_RIGHT, ARROW_CONE_BASE_Y);
    conePath.close();
    const coneBrush = new drawing.Brush();
    coneBrush.setColor({ alpha: 120, red: COLOR_BLUE_R, green: COLOR_BLUE_G, blue: COLOR_BLUE_B });
    coneBrush.setAntiAlias(true);
    canvas.attachBrush(coneBrush);
    canvas.drawPath(conePath);

    // 锥形顶部小尖端（加深）
    const tipPath = new drawing.Path();
    tipPath.moveTo(ARROW_CONE_LEFT + 2, ARROW_CONE_BASE_Y - 6);
    tipPath.lineTo(ARROW_CIRCLE_CX, ARROW_CONE_TOP);
    tipPath.lineTo(ARROW_CONE_RIGHT - 2, ARROW_CONE_BASE_Y - 6);
    tipPath.close();
    const tipBrush = new drawing.Brush();
    tipBrush.setColor({ alpha: 80, red: COLOR_BLUE_R, green: COLOR_BLUE_G, blue: COLOR_BLUE_B });
    tipBrush.setAntiAlias(true);
    canvas.attachBrush(tipBrush);
    canvas.drawPath(tipPath);

    // ── 白色外圈（border） ──
    const whiteBrush = new drawing.Brush();
    whiteBrush.setColor({ alpha: 255, red: COLOR_WHITE_R, green: COLOR_WHITE_G, blue: COLOR_WHITE_B });
    whiteBrush.setAntiAlias(true);
    canvas.attachBrush(whiteBrush);

    const whitePen = new drawing.Pen();
    whitePen.setColor({ alpha: 255, red: COLOR_WHITE_R, green: COLOR_WHITE_G, blue: COLOR_WHITE_B });
    whitePen.setStrokeWidth(3);
    whitePen.setAntiAlias(true);
    canvas.attachPen(whitePen);

    canvas.drawCircle(ARROW_CIRCLE_CX, ARROW_CIRCLE_CY, ARROW_CIRCLE_R_OUTER);

    // ── 蓝色实心圆（内核） ──
    const blueBrush = new drawing.Brush();
    blueBrush.setColor({ alpha: 255, red: COLOR_BLUE_R, green: COLOR_BLUE_G, blue: COLOR_BLUE_B });
    blueBrush.setAntiAlias(true);
    canvas.attachBrush(blueBrush);
    canvas.detachPen();
    canvas.drawCircle(ARROW_CIRCLE_CX, ARROW_CIRCLE_CY, ARROW_CIRCLE_R);

    return pixelMap;
  } catch (e) {
    console.error('[createLocationArrowIcon] failed:', JSON.stringify(e));
    return null;
  }
}
