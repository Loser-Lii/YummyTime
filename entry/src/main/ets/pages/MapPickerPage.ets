import { MapComponent, mapCommon, map } from '@kit.MapKit';
import { AsyncCallback, BusinessError } from '@kit.BasicServicesKit';
import { geoLocationManager } from '@kit.LocationKit';
import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { promptAction, router } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { LocationPickerResult } from '../shared/LocationPickerResult';

@Entry
@Component
struct MapPickerPage {
  private mapOptions?: mapCommon.MapOptions;
  private mapCallback?: AsyncCallback<map.MapComponentController>;
  private mapController?: map.MapComponentController;
  private mapEventManager?: map.MapEventManager;
  @State isLocating: boolean = true;
  @State selectedAddress: string = '移动地图选择位置';

  // 初始地图中心：路由参数（重选时传入）> 北京兜底
  private getInitialCenter(): mapCommon.LatLng {
    let params = router.getParams() as Record<string, Object>;
    if (params && params['initLat'] !== undefined && params['initLng'] !== undefined) {
      return { latitude: params['initLat'] as number, longitude: params['initLng'] as number };
    }
    return { latitude: 39.9, longitude: 116.4 };
  }

  aboutToAppear(): void {
    let center = this.getInitialCenter();
    this.mapOptions = {
      position: {
        target: center,
        zoom: 15
      },
      zoomControlsEnabled: true,
      scaleControlsEnabled: true,
      myLocationControlsEnabled: true
    };

    this.mapCallback = async (err: BusinessError, mapController: map.MapComponentController) => {
      if (!err) {
        this.mapController = mapController;
        this.mapController.setMyLocationEnabled(true);
        // 注册相机移动结束事件：拖拽地图结束后自动更新地址
        this.mapEventManager = this.mapController.getEventManager();
        this.mapEventManager.on('cameraIdle', () => {
          this.onMapIdle();
        });
        this.requestPermissionAndLocate();
      }
    };
  }

  async requestPermissionAndLocate(): Promise<void> {
    let atManager = abilityAccessCtrl.createAtManager();
    let context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    try {
      await atManager.requestPermissionsFromUser(context,
        ['ohos.permission.LOCATION', 'ohos.permission.APPROXIMATELY_LOCATION']);
      this.moveToMyLocation();
    } catch (_e) {
      this.isLocating = false;
    }
  }

  async moveToMyLocation(): Promise<void> {
    // 第一步：用系统缓存位置秒开定位（已有权限时毫秒级返回）
    try {
      let lastLoc = await geoLocationManager.getLastLocation();
      if (lastLoc) {
        let gcj02: mapCommon.LatLng = await map.convertCoordinate(
          mapCommon.CoordinateType.WGS84,
          mapCommon.CoordinateType.GCJ02,
          { latitude: lastLoc.latitude, longitude: lastLoc.longitude }
        );
        this.mapController?.moveCamera(map.newLatLng(gcj02, 16));
        this.reverseGeocode(gcj02.latitude, gcj02.longitude);
        this.isLocating = false;
      }
    } catch (_e) {
      // 无缓存或无权限，继续第二步
    }
    // 第二步：获取精确位置校准
    try {
      let request: geoLocationManager.SingleLocationRequest = {
        locatingPriority: geoLocationManager.LocatingPriority.PRIORITY_ACCURACY,
        locatingTimeoutMs: 10000
      };
      let location: geoLocationManager.Location = await geoLocationManager.getCurrentLocation(request);
      let gcj02: mapCommon.LatLng = await map.convertCoordinate(
        mapCommon.CoordinateType.WGS84,
        mapCommon.CoordinateType.GCJ02,
        { latitude: location.latitude, longitude: location.longitude }
      );
      this.mapController?.moveCamera(map.newLatLng(gcj02, 16));
      this.reverseGeocode(gcj02.latitude, gcj02.longitude);
    } catch (_e) {
      promptAction.showToast({ message: '定位失败，请检查权限', duration: 2000 });
    }
    this.isLocating = false;
  }

  async onMapIdle(): Promise<void> {
    let pos = this.mapController?.getCameraPosition();
    if (pos && pos.target) {
      this.reverseGeocode(pos.target.latitude, pos.target.longitude);
    }
  }

  async reverseGeocode(lat: number, lng: number): Promise<void> {
    try {
      let request: geoLocationManager.ReverseGeoCodeRequest = {
        latitude: lat,
        longitude: lng,
        maxItems: 1
      };
      geoLocationManager.getAddressesFromLocation(request, (err, data) => {
        if (!err && data && data.length > 0) {
          this.selectedAddress = data[0].placeName || `${lat.toFixed(4)}, ${lng.toFixed(4)}`;
        } else {
          this.selectedAddress = `${lat.toFixed(6)}, ${lng.toFixed(6)}`;
        }
      });
    } catch (_e) {
      this.selectedAddress = `${lat.toFixed(6)}, ${lng.toFixed(6)}`;
    }
  }

  private async packSnapshot(controller: map.MapComponentController): Promise<ArrayBuffer> {
    const pixelMap: image.PixelMap = await controller.snapshot();
    try {
      const packer: image.ImagePacker = image.createImagePacker();
      try {
        const packingOption: image.PackingOption = {
          format: 'image/jpeg',
          quality: 95
        };
        return await packer.packing(pixelMap, packingOption);
      } finally {
        await packer.release();
      }
    } finally {
      await pixelMap.release();
    }
  }

  async confirmLocation(): Promise<void> {
    let pos = this.mapController?.getCameraPosition();
    if (!pos || !pos.target) {
      promptAction.showToast({ message: '地图尚未加载完成', duration: 2000 });
      return;
    }

    // 截图保存地图快照到临时文件
    let snapshotPath: string = '';
    if (this.mapController) {
      try {
        const data: ArrayBuffer = await this.packSnapshot(this.mapController);
        const context: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
        const filePath: string = `${context.cacheDir}/map_snap_${Date.now()}.jpg`;
        const file: fs.File = await fs.open(filePath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
        try {
          await fs.write(file.fd, data);
        } finally {
          await fs.close(file);
        }
        snapshotPath = filePath;
      } catch (e) {
        console.error('[MapPicker] snapshot failed:', JSON.stringify(e));
      }
    }

    // 使用共享模块传递选点数据 + 截图路径
    LocationPickerResult.setResult(pos.target.latitude, pos.target.longitude, this.selectedAddress, snapshotPath);
    this.getUIContext().getRouter().back();
  }

  build() {
    Column() {
      // 顶部栏
      Row() {
        Text('取消')
          .fontSize('15fp')
          .fontColor('#333')
          .padding({ left: '16vp' })
          .onClick(() => this.getUIContext().getRouter().back())
        Blank()
        Text('选择位置')
          .fontSize('16fp')
          .fontWeight(FontWeight.Medium)
          .fontColor('#000')
        Blank()
        Text('确认')
          .fontSize('15fp')
          .fontColor('#EB7142')
          .fontWeight(FontWeight.Medium)
          .padding({ right: '16vp' })
          .onClick(() => this.confirmLocation())
      }
      .width('100%')
      .height('48vp')
      .backgroundColor(Color.White)

      // 地图
      Stack({ alignContent: Alignment.Center }) {
        MapComponent({
          mapOptions: this.mapOptions,
          mapCallback: this.mapCallback
        })
          .width('100%')
          .height('100%')

        // 中心十字准星
        Column() {
          Image($r('app.media.location_pin'))
            .width('32vp')
            .height('32vp')
            .translate({ x: 0, y: -18 })
        }
        .hitTestBehavior(HitTestMode.None)
      }
      .width('100%')
      .layoutWeight(1)

      // 底部地址信息 + 确认
      Column() {
        Row() {
          Column() {
            Text(this.selectedAddress)
              .fontSize('14fp')
              .fontColor('#333')
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            if (this.isLocating) {
              Text('正在定位...')
                .fontSize('12fp')
                .fontColor('#999')
            }
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Button('确认选点')
            .fontSize('15fp')
            .fontColor(Color.White)
            .backgroundColor('#EB7142')
            .borderRadius('8vp')
            .height('40vp')
            .padding({ left: '20vp', right: '20vp' })
            .onClick(() => this.confirmLocation())
        }
        .width('100%')
        .padding({ left: '16vp', right: '16vp', top: '12vp', bottom: '12vp' })
      }
      .width('100%')
      .backgroundColor(Color.White)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF9F2')
  }
}
