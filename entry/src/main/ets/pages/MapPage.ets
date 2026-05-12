import { MapComponent, mapCommon, map, navi } from '@kit.MapKit';
import { AsyncCallback, BusinessError } from '@kit.BasicServicesKit';
import { geoLocationManager } from '@kit.LocationKit';
import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { router, promptAction } from '@kit.ArkUI';
import { FoodPostClass } from '../model/FoodPostModel';
import DataService from '../services/DataService';
import { createBubblePinIcon, loadCategoryIcon } from '../utils/MarkerThumbnail';
import { image } from '@kit.ImageKit';
import { NoteDetailSheet } from '../components/NoteDetailSheet';

// ── 分类图标资源配置映射 ──
const CATEGORY_RES_MAP: Record<string, Resource> = {
  '正餐': $r('app.media.category_meal'),
  '小吃': $r('app.media.category_snack'),
  '饮品': $r('app.media.category_drink'),
  '甜品': $r('app.media.category_dessert'),
  '夜宵': $r('app.media.category_night'),
};

// ── 筛选等级 ──
class FilterLevel {
  label: string = '';
  value: number = 0;

  constructor(label: string, value: number) {
    this.label = label;
    this.value = value;
  }
}

// ── 气泡 Pin 固定尺寸 ──
const PIN_WIDTH = 280;

@Entry
@Component
export default struct MapPage {
  private mapOptions?: mapCommon.MapOptions;
  private mapCallback?: AsyncCallback<map.MapComponentController>;
  private mapController?: map.MapComponentController;
  private mapEventManager?: map.MapEventManager;
  @State posts: FoodPostClass[] = [];
  @State selectedFilter: number = 0;
  @State hasPermission: boolean = false;
  @State isLoading: boolean = true;
  // 笔记详情遮罩
  @State showNoteOverlay: boolean = false;
  @State noteOverlayPostId: string = '';
  // 路线规划
  @State isRouteVisible: boolean = false;
  @State routeDistance: string = '';
  @State routeDuration: string = '';
  @State selectedTravelMode: number = 0; // 0:步行 1:驾车 2:骑行
  private mapPolyline?: map.MapPolyline;
  private lastNaviPostId: string = '';
  // postId → FoodPostClass 索引
  private postById: Map<string, FoodPostClass> = new Map();
  // 外部导航定位标记
  private externalTargetLat: number = 0;
  private externalTargetLng: number = 0;
  private externalTargetName: string = '';

  // ── 图标缓存 ──
  private iconCache: Map<string, image.PixelMap> = new Map();
  private categoryIconCache: Map<string, image.PixelMap> = new Map();

  private filterLevels: FilterLevel[] = [
    new FilterLevel('全部', 0),
    new FilterLevel('>10 赞', 10),
    new FilterLevel('>50 赞', 50),
    new FilterLevel('>100 赞', 100)
  ];

  // ── 自定义信息窗 ──
  @BuilderParam customInfoWindow: ($$: map.MarkerDelegate) => void = this.buildInfoWindow;

  @Builder
  buildInfoWindow($$: map.MarkerDelegate) {
    Column() {
      if (this.postById.has($$.marker!.getTitle())) {
        this.InfoWindowContent($$.marker!.getTitle())
      } else {
        Text($$.marker!.getSnippet())
          .fontSize('13fp')
          .fontColor('#333')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: '4vp' }) {
          Text('查看详情')
            .fontSize('13fp')
            .fontColor('#EB7142')
            .fontWeight(FontWeight.Medium)
        }
        .margin({ top: '6vp' })
        .onClick(() => {
          const postId = $$.marker!.getTitle();
          if (postId.length > 0) {
            router.pushUrl({ url: 'pages/PostDetailPage', params: { 'postId': postId } });
          }
        })
      }
    }
    .padding('10vp')
    .backgroundColor(Color.White)
    .borderRadius('10vp')
    .border({ width: 1, color: '#F0E0D0', radius: '10vp' })
  }

  @Builder
  InfoWindowContent(postId: string) {
    Column() {
      if (this.postById.has(postId)) {
        Image(CATEGORY_RES_MAP[this.postById.get(postId)!.category] ?? $r('app.media.location_pin'))
          .width('28vp')
          .height('28vp')
          .objectFit(ImageFit.Contain)
          .margin({ bottom: '4vp' })
        Text(this.postById.get(postId)!.location || this.postById.get(postId)!.title)
          .fontSize('14fp')
          .fontColor('#333')
          .fontWeight(FontWeight.Medium)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row({ space: '3vp' }) {
          Text('⭐')
            .fontSize('11fp')
          Text(this.postById.get(postId)!.rating.toFixed(1))
            .fontSize('12fp')
            .fontColor('#FF9500')
            .fontWeight(FontWeight.Bold)
          Text(`❤ ${this.postById.get(postId)!.likes}`)
            .fontSize('10fp')
            .fontColor('#999')
        }
        .margin({ top: '3vp' })
        Row({ space: '4vp' }) {
          Text('📋 查看笔记')
            .fontSize('12fp')
            .fontColor(Color.White)
            .fontWeight(FontWeight.Medium)
        }
        .padding({ left: '12vp', right: '12vp', top: '5vp', bottom: '5vp' })
        .backgroundColor('#EB7142')
        .borderRadius('12vp')
        .margin({ top: '6vp' })
        .stateStyles({
          pressed: {
            .backgroundColor('#CC5C30')
            .opacity(0.85)
          },
          normal: {
            .backgroundColor('#EB7142')
            .opacity(1)
          }
        })
        .onClick(() => {
          this.noteOverlayPostId = postId;
          this.showNoteOverlay = true;
        })
      }
    }
  }

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, Object>;
    let targetLat = 39.9;
    let targetLng = 116.4;
    let targetZoom = 12;
    if (params && params['centerLat'] && params['centerLng']) {
      targetLat = params['centerLat'] as number;
      targetLng = params['centerLng'] as number;
      targetZoom = 16;
      // 保存外部导航定位信息，用于跳过 meLocation 覆盖及添加标记
      this.externalTargetLat = targetLat;
      this.externalTargetLng = targetLng;
      this.externalTargetName = (params['centerName'] as string) || '';
    }
    this.mapOptions = {
      position: {
        target: { latitude: targetLat, longitude: targetLng },
        zoom: targetZoom
      },
      myLocationControlsEnabled: true,
      scaleControlsEnabled: true,
      zoomControlsEnabled: true
    };

    this.mapCallback = async (err: BusinessError, mapController: map.MapComponentController) => {
      if (!err) {
        this.mapController = mapController;
        this.mapEventManager = mapController.getEventManager();

        this.mapEventManager.on('mapLoad', () => {
          // 外部导航：在目标位置添加标记并跳过定位到我的位置
          if (this.externalTargetLat !== 0 && this.externalTargetLng !== 0) {
            this.addExternalMarker();
          }
          this.checkAndRequestPermission();
        });

        this.mapEventManager.on('markerClick', (marker: map.Marker) => {
          // 点击 Marker：缩小再弹回（模拟按下松手感）
          let scaleAnim = new map.ScaleAnimation(1.0, 0.94, 1.0, 0.94);
          scaleAnim.setDuration(180);
          scaleAnim.setRepeatCount(1);
          scaleAnim.setRepeatMode(map.AnimationRepeatMode.REVERSE);
          marker.setAnimation(scaleAnim);
          marker.startAnimation();
          // 每条笔记独立展示：直接滑出笔记详情面板
          const postId: string = marker.getTitle();
          if (postId.length > 0) {
            this.noteOverlayPostId = postId;
            this.showNoteOverlay = true;
          }
        });

        if (this.posts.length > 0) {
          this.addMarkers();
        }
      }
    };

    this.loadMapPosts();
  }

  onPageShow(): void {
    if (this.mapController) {
      this.mapController.show();
    }
    this.loadMapPosts();
  }

  onPageHide(): void {
    if (this.mapController) {
      this.mapController.hide();
    }
  }

  // ── 加载笔记数据（不再聚合店铺） ──
  async loadMapPosts(): Promise<void> {
    this.isLoading = true;
    const minLikes: number = this.filterLevels[this.selectedFilter].value;
    this.posts = await DataService.getMapPosts(minLikes);
    // 重建索引
    this.postById.clear();
    for (const post of this.posts) {
      this.postById.set(post.id, post);
    }
    this.isLoading = false;
    if (this.mapController) {
      this.addMarkers();
    }
  }

  // ── 添加标记（每条笔记一个标记，使用气泡 Pin 图标） ──
  async addMarkers(): Promise<void> {
    if (!this.mapController) {
      return;
    }
    this.mapController.clear();
    this.iconCache.clear();
    this.categoryIconCache.clear();

    const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    // 分类图标目标像素尺寸（与气泡内橙色圆区域匹配）
    const iconPixelSize = Math.round(28 * PIN_WIDTH / 120);

    for (const post of this.posts) {
      // 按评分+分类缓存气泡图标
      const cacheKey = `${post.rating.toFixed(1)}_${post.category}`;
      let icon: image.PixelMap | null = this.iconCache.get(cacheKey) ?? null;

      if (!icon) {
        // 加载分类图标
        let categoryIcon: image.PixelMap | null = this.categoryIconCache.get(post.category) ?? null;
        if (!categoryIcon) {
          categoryIcon = await loadCategoryIcon(ctx, post.category, iconPixelSize);
          if (categoryIcon) {
            this.categoryIconCache.set(post.category, categoryIcon);
          }
        }

        icon = await createBubblePinIcon(post.rating, PIN_WIDTH, categoryIcon ?? undefined);
        if (icon) {
          this.iconCache.set(cacheKey, icon);
        }
      }

      const snippetStr = `${post.category}  ❤${post.likes}  ⭐${post.rating.toFixed(1)}`;

      const markerOpts: mapCommon.MarkerOptions = {
        position: { latitude: post.latitude, longitude: post.longitude },
        title: post.id,
        snippet: snippetStr,
        clickable: true,
        anchorU: 0.5,
        anchorV: 1.0,
        annotations: [{
          content: post.location || post.title,
          fontStyle: 2,
          strokeWidth: 1,
          fontSize: 12
        }],
        collisionRule: mapCommon.CollisionRule.ALL,
        annotationPosition: mapCommon.TextPosition.BOTTOM
      };

      if (icon) {
        markerOpts.icon = icon;
      }

      try {
        await this.mapController!.addMarker(markerOpts);
      } catch (_e) {
        console.error('[MapPage] addMarker failed for', post.id);
      }
    }
  }

  // ── 筛选 ──
  onFilterChange(index: number): void {
    this.selectedFilter = index;
    this.loadMapPosts();
  }

  // ── 关闭笔记详情遮罩 ──
  closeNoteOverlay(): void {
    this.showNoteOverlay = false;
    this.noteOverlayPostId = '';
  }

  // ── 定位权限 ──
  async checkAndRequestPermission(): Promise<void> {
    const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
    const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      const result = await atManager.requestPermissionsFromUser(ctx,
        ['ohos.permission.LOCATION', 'ohos.permission.APPROXIMATELY_LOCATION']);
      if (result.authResults !== null && result.authResults[0] === 0) {
        this.hasPermission = true;
        this.mapController?.setMyLocationEnabled(true);
        // 外部导航跳转时不覆盖居中坐标
        if (this.externalTargetLat === 0 && this.externalTargetLng === 0) {
          this.moveToMyLocation();
        }
      }
    } catch (_e) {
      // 用户拒绝
    }
  }

  // ── 外部导航添加目标位置标记 ──
  async addExternalMarker(): Promise<void> {
    if (!this.mapController) {
      return;
    }
    const infoWin = this.externalTargetName || '目标位置';
    const markerOpts: mapCommon.MarkerOptions = {
      position: { latitude: this.externalTargetLat, longitude: this.externalTargetLng },
      title: infoWin,
      snippet: `📍 ${infoWin}`,
      clickable: true,
      anchorU: 0.5,
      anchorV: 1.0,
      annotations: [{
        content: infoWin,
        fontStyle: 2,
        strokeWidth: 1,
        fontSize: 12
      }],
      collisionRule: mapCommon.CollisionRule.ALL,
      annotationPosition: mapCommon.TextPosition.BOTTOM
    };
    try {
      await this.mapController.addMarker(markerOpts);
    } catch (_e) {
      console.error('[MapPage] addExternalMarker failed');
    }
  }

  // ── 定位到我的位置 ──
  async moveToMyLocation(): Promise<void> {
    try {
      let hasQuickLoc: boolean = false;
      try {
        const lastLoc: geoLocationManager.Location | undefined = await geoLocationManager.getLastLocation();
        if (lastLoc && lastLoc.latitude !== 0 && lastLoc.longitude !== 0) {
          const gcj02: mapCommon.LatLng = await map.convertCoordinate(
            mapCommon.CoordinateType.WGS84, mapCommon.CoordinateType.GCJ02,
            { latitude: lastLoc.latitude, longitude: lastLoc.longitude }
          );
          this.mapController?.animateCamera(map.newLatLng(gcj02, 15), 500);
          hasQuickLoc = true;
        }
      } catch (_) {
        // 无缓存位置
      }

      const request: geoLocationManager.SingleLocationRequest = {
        locatingPriority: geoLocationManager.LocatingPriority.PRIORITY_ACCURACY,
        locatingTimeoutMs: 10000
      };
      const location: geoLocationManager.Location = await geoLocationManager.getCurrentLocation(request);
      const gcj02: mapCommon.LatLng = await map.convertCoordinate(
        mapCommon.CoordinateType.WGS84, mapCommon.CoordinateType.GCJ02,
        { latitude: location.latitude, longitude: location.longitude }
      );
      this.mapController?.animateCamera(map.newLatLng(gcj02, 15), 500);
      if (!hasQuickLoc) {
        promptAction.showToast({ message: '已定位到当前位置', duration: 2000 });
      }
    } catch (_e) {
      promptAction.showToast({ message: '定位失败，请检查定位权限', duration: 2000 });
    }
  }

  // ── 路线规划（从当前位置到探店位置） ──
  async startNaviRoute(): Promise<void> {
    const postId = this.noteOverlayPostId;
    this.lastNaviPostId = postId;
    this.closeNoteOverlay();

    const post = this.postById.get(postId);
    if (!post || (!post.latitude && !post.longitude)) {
      promptAction.showToast({ message: '暂无位置信息', duration: 2000 });
      return;
    }

    // 确保定位权限已授予
    if (!this.hasPermission) {
      promptAction.showToast({ message: '正在请求定位权限...', duration: 1500 });
      await this.checkAndRequestPermission();
      if (!this.hasPermission) {
        promptAction.showToast({ message: '需要定位权限才能规划路线', duration: 2000 });
        return;
      }
    }

    // 获取当前位置（WGS84 → GCJ02）
    let myLatLng: mapCommon.LatLng;
    try {
      try {
        const lastLoc: geoLocationManager.Location | undefined =
          await geoLocationManager.getLastLocation();
        if (lastLoc && lastLoc.latitude !== 0) {
          myLatLng = await map.convertCoordinate(
            mapCommon.CoordinateType.WGS84, mapCommon.CoordinateType.GCJ02,
            { latitude: lastLoc.latitude, longitude: lastLoc.longitude }
          );
        } else {
          throw new Error('no cached location');
        }
      } catch (_) {
        const request: geoLocationManager.SingleLocationRequest = {
          locatingPriority: geoLocationManager.LocatingPriority.PRIORITY_ACCURACY,
          locatingTimeoutMs: 10000
        };
        const location = await geoLocationManager.getCurrentLocation(request);
        myLatLng = await map.convertCoordinate(
          mapCommon.CoordinateType.WGS84, mapCommon.CoordinateType.GCJ02,
          { latitude: location.latitude, longitude: location.longitude }
        );
      }
    } catch (locErr) {
      const err = locErr as BusinessError;
      console.error(`获取位置失败: Code is ${err.code}, message is ${err.message}`);
      promptAction.showToast({ message: '获取位置失败，请确认定位服务已开启', duration: 2000 });
      return;
    }

    // 路线规划
    try {
      const destLatLng: mapCommon.LatLng = {
        latitude: post.latitude,
        longitude: post.longitude
      };

      // 根据出行方式规划路线
      let result: navi.RouteResult;
      if (this.selectedTravelMode === 0) {
        const params: navi.RouteParams = {
          origins: [myLatLng],
          destination: destLatLng,
          language: 'zh_CN'
        };
        result = await navi.getWalkingRoutes(params);
      } else if (this.selectedTravelMode === 1) {
        const params: navi.DrivingRouteParams = {
          origins: [myLatLng],
          destination: destLatLng,
          language: 'zh_CN'
        };
        result = await navi.getDrivingRoutes(params);
      } else {
        const params: navi.RouteParams = {
          origins: [myLatLng],
          destination: destLatLng,
          language: 'zh_CN'
        };
        result = await navi.getCyclingRoutes(params);
      }

      if (result.routes.length > 0) {
        const modeText = ['步行', '驾车', '骑行'][this.selectedTravelMode] ?? '未知';
        console.info(`Succeeded in getting ${modeText} routes.`);
        const route = result.routes[0];
        // 汇总 steps 中的距离和耗时
        let totalDistance = 0;
        let totalDuration = 0;
        for (const step of route.steps) {
          totalDistance += step.distance ?? 0;
          totalDuration += step.duration ?? 0;
        }
        this.routeDistance = this.formatRouteDistance(totalDistance);
        this.routeDuration = this.formatRouteDuration(totalDuration);

        // 清除旧路线
        await this.clearRoute();

        // 绘制路线
        const points = route.overviewPolyline && route.overviewPolyline.length > 0
          ? route.overviewPolyline : [myLatLng, destLatLng];
        const polylineOpts: mapCommon.MapPolylineOptions = {
          points: points,
          color: 0xFFEB7142,
          width: 8,
          clickable: false,
          visible: true,
          zIndex: 10
        };
        this.mapPolyline = await this.mapController?.addPolyline(polylineOpts);
        this.isRouteVisible = true;

        // 调整视野使路线完整可见
        const bounds: mapCommon.LatLngBounds = {
          southwest: {
            latitude: Math.min(myLatLng.latitude, destLatLng.latitude) - 0.005,
            longitude: Math.min(myLatLng.longitude, destLatLng.longitude) - 0.005
          },
          northeast: {
            latitude: Math.max(myLatLng.latitude, destLatLng.latitude) + 0.005,
            longitude: Math.max(myLatLng.longitude, destLatLng.longitude) + 0.005
          }
        };
        this.mapController?.animateCamera(map.newLatLngBounds(bounds, 40), 500);
      } else {
        promptAction.showToast({ message: '未找到可行路线', duration: 2000 });
      }
    } catch (routeErr) {
      const err = routeErr as BusinessError;
      console.error(`路线规划失败: code=${err.code}, message=${err.message}`);
      let msg = '路线规划失败';
      if (err.code === 1002600003) {
        msg = '地图鉴权失败，请检查AGC地图服务配置及签名';
      } else if (err.code === 1002600004) {
        msg = '未开通地图服务权限，请在AGC中开启地图服务';
      } else if (err.code === 1002600002 || err.code === 1002600005) {
        msg = '网络不可用，请检查网络连接';
      } else {
        msg = `路线规划失败 (${err.code})，请检查网络或AGC配置`;
      }
      promptAction.showToast({ message: msg, duration: 2000 });
    }
  }

  // ── 格式化路线距离 ──
  formatRouteDistance(distance: number): string {
    if (distance >= 1000) {
      return `${(distance / 1000).toFixed(1)} 公里`;
    }
    return `${distance.toFixed(0)} 米`;
  }

  // ── 格式化路线耗时 ──
  formatRouteDuration(duration: number): string {
    if (duration >= 3600) {
      const h = Math.floor(duration / 3600);
      const m = Math.floor((duration % 3600) / 60);
      return `约 ${h} 小时 ${m} 分钟`;
    }
    if (duration >= 60) {
      return `约 ${Math.floor(duration / 60)} 分钟`;
    }
    return `约 ${duration.toFixed(0)} 秒`;
  }

  // ── 清除路线 ──
  async clearRoute(): Promise<void> {
    if (this.mapPolyline) {
      try {
        this.mapPolyline.remove();
      } catch (_) {
        // ignore
      }
      this.mapPolyline = undefined;
    }
    this.isRouteVisible = false;
    this.routeDistance = '';
    this.routeDuration = '';
  }

  // ── 切换出行方式 ──
  switchTravelMode(mode: number): void {
    if (this.selectedTravelMode === mode || !this.isRouteVisible) {
      return;
    }
    this.selectedTravelMode = mode;
    // 使用保存的 postId 重新规划路线
    this.noteOverlayPostId = this.lastNaviPostId;
    this.startNaviRoute();
  }

  // ── 格式化时间 ──
  formatTime(timestamp: number): string {
    const diff = Date.now() - timestamp;
    if (diff < 60 * 1000) return '刚刚';
    if (diff < 60 * 60 * 1000) return Math.floor(diff / (60 * 1000)) + '分钟前';
    if (diff < 24 * 60 * 60 * 1000) return Math.floor(diff / (60 * 60 * 1000)) + '小时前';
    if (diff < 7 * 24 * 60 * 60 * 1000) return Math.floor(diff / (24 * 60 * 60 * 1000)) + '天前';
    const date = new Date(timestamp);
    return `${date.getMonth() + 1}月${date.getDate()}日`;
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        // ── 顶部筛选栏 ──
        Row({ space: '10vp' }) {
          ForEach(this.filterLevels, (item: FilterLevel, index: number) => {
            Text(item.label)
              .fontSize('13fp')
              .fontColor(this.selectedFilter === index ? Color.White : '#666')
              .fontWeight(this.selectedFilter === index ? FontWeight.Bold : FontWeight.Normal)
              .padding({ left: '14vp', right: '14vp', top: '6vp', bottom: '6vp' })
              .backgroundColor(this.selectedFilter === index ? '#EB7142' : '#F5F5F5')
              .borderRadius('16vp')
              .onClick(() => this.onFilterChange(index))
          }, (item: FilterLevel, index: number): string => index.toString())
        }
        .width('100%')
        .padding({ left: '12vp', right: '12vp', top: '10vp', bottom: '8vp' })
        .backgroundColor(Color.White)

        // ── 地图 + 加载态 ──
        Stack({ alignContent: Alignment.TopEnd }) {
          MapComponent({
            mapOptions: this.mapOptions,
            mapCallback: this.mapCallback,
            customInfoWindow: this.customInfoWindow
          })
            .width('100%')
            .layoutWeight(1)

          if (this.isLoading) {
            Row({ space: '6vp' }) {
              LoadingProgress()
                .width('16vp')
                .height('16vp')
                .color('#EB7142')
              Text('加载中...')
                .fontSize('12fp')
                .fontColor('#666')
            }
            .padding({ left: '12vp', right: '12vp', top: '6vp', bottom: '6vp' })
            .backgroundColor('#FFF9F2')
            .borderRadius('8vp')
            .margin({ top: '12vp', right: '12vp' })
          }
        }
        .width('100%')
        .layoutWeight(1)

        // ── 路线信息 / 底部统计 ──
        if (this.isRouteVisible) {
          Column() {
            // 出行方式切换
            Row({ space: '8vp' }) {
              ForEach([
                { label: '步行', mode: 0 },
                { label: '驾车', mode: 1 },
                { label: '骑行', mode: 2 }
              ], (item: Record<string, Object>) => {
                Text(item.label as string)
                  .fontSize('13fp')
                  .fontColor(this.selectedTravelMode === (item.mode as number) ?
                    Color.White : '#666')
                  .fontWeight(this.selectedTravelMode === (item.mode as number) ?
                    FontWeight.Bold : FontWeight.Normal)
                  .padding({ left: '12vp', right: '12vp', top: '5vp', bottom: '5vp' })
                  .backgroundColor(this.selectedTravelMode === (item.mode as number) ?
                    '#EB7142' : '#F5F5F5')
                  .borderRadius('14vp')
                  .onClick(() => this.switchTravelMode(item.mode as number))
              }, (_item: Record<string, Object>, index: number) => index.toString())
              Blank()
              Text('关闭导航')
                .fontSize('12fp')
                .fontColor('#FF4D4F')
                .padding({ left: '8vp', right: '8vp', top: '4vp', bottom: '4vp' })
                .onClick(() => this.clearRoute())
            }
            .width('100%')
            .margin({ bottom: '6vp' })

            // 路线摘要
            Row({ space: '12vp' }) {
              Text(this.routeDistance)
                .fontSize('14fp')
                .fontWeight(FontWeight.Bold)
                .fontColor('#EB7142')
              Text(this.routeDuration)
                .fontSize('13fp')
                .fontColor('#999')
            }
            .width('100%')
          }
          .width('100%')
          .padding({ left: '16vp', right: '16vp', top: '8vp', bottom: '8vp' })
          .backgroundColor(Color.White)
        } else {
          Row() {
            Text(`共 ${this.posts.length} 篇笔记`)
              .fontSize('12fp')
              .fontColor('#999')
            Blank()
            Text('点击标记查看笔记')
              .fontSize('12fp')
              .fontColor('#EB7142')
          }
          .width('100%')
          .padding({ left: '16vp', right: '16vp', top: '8vp', bottom: '8vp' })
          .backgroundColor(Color.White)
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#FFF9F2')

      // ── 笔记详情遮罩浮层（80%） ──
      if (this.showNoteOverlay && this.noteOverlayPostId !== '') {
        // 半透明暗遮罩
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#55000000')
          .onClick(() => this.closeNoteOverlay())

        // 底部面板 — 占屏幕 80%
        Column() {
          NoteDetailSheet({
            postId: this.noteOverlayPostId,
            onClose: () => this.closeNoteOverlay(),
            onNavigate: () => this.startNaviRoute()
          })
        }
        .width('100%')
        .height('80%')
        .backgroundColor(Color.White)
        .borderRadius({ topLeft: '16vp', topRight: '16vp' })
        .transition(TransitionEffect.OPACITY
          .combine(TransitionEffect.translate({ y: '100%' }))
          .animation({ duration: 300, curve: Curve.EaseOut }))
      }

    }
    .width('100%')
    .height('100%')
  }
}
