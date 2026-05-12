import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import DataService from '../services/DataService';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { LocationPickerResult } from '../shared/LocationPickerResult';
import { geoLocationManager } from '@kit.LocationKit';

interface MapPickerRouteParams {
  initLat: number;
  initLng: number;
}

const MAX_IMAGES = 9;
const TASTE_OPTIONS: string[] = [
  '辣味', '甜食', '清淡', '酸味', '油炸', '烧烤',
  '面食', '米饭', '火锅', '日料', '韩料', '西餐'
];

@Entry
@Component
struct CreateEditPostPage {
  @State uploadedImages: string[] = [];
  @State title: string = '';
  @State description: string = '';
  @State selectedCategory: string = '正餐';
  @State selectedTastes: string[] = [];
  @State shopName: string = '';
  @State locationAddress: string = '';
  @State locationLat: number = 0;
  @State locationLng: number = 0;
  @State price: string = '';
  @State rating: number = 0;
  @State isEditMode: boolean = false;
  @State hasPickedLocation: boolean = false;
  @State isGeocoding: boolean = false;   // 反向编码进行中
  @State snapshotPath: string = '';     // 地图截图文件路径
  @State dragSrcIdx: number = -1;   // 拖拽源索引
  @State dragHoverIdx: number = -1; // 拖拽悬停目标索引
  private editPostId: string = '';
  private categories: string[] = ['正餐', '小吃', '饮品', '甜品', '夜宵'];

  aboutToAppear(): void {
    let params = router.getParams() as Record<string, Object>;
    // 编辑模式
    if (params && params['postId']) {
      this.isEditMode = true;
      this.editPostId = params['postId'] as string;
      this.loadPost();
      return;
    }
    // 新发布：接收 MainPage 传过来的图片
    if (params && params['imageSrcs']) {
      this.uploadedImages = params['imageSrcs'] as string[];
    }
  }

  // router.back() 返回时不会触发 aboutToAppear，需要在 onPageShow 中接收地图选点参数
  onPageShow(): void {
    // 从共享模块读取地图选点数据（最可靠的方式，不依赖路由生命周期）
    let result = LocationPickerResult.consume();
    if (result) {
      let data = result; // 捕获非空引用，供 setTimeout 闭包使用
      this.locationLat = data.lat;
      this.locationLng = data.lng;
      this.locationAddress = data.address;
      // 使用 setTimeout 将 @State 变更推迟到下一帧，确保 UI 正确重建
      setTimeout(() => {
        this.snapshotPath = data.snapshotPath;
        this.hasPickedLocation = true;
      }, 0);
      return;
    }
    // 兼容：从 router params 读取
    let params = this.getUIContext().getRouter().getParams() as Record<string, Object>;
    if (params && params['pickerLat'] !== undefined) {
      this.locationLat = params['pickerLat'] as number;
      this.locationLng = params['pickerLng'] as number;
      this.locationAddress = params['pickerAddress'] as string;
      let path = params['pickerSnapshot'] as string | undefined;
      setTimeout(() => {
        this.snapshotPath = path || '';
        this.hasPickedLocation = true;
      }, 0);
    }
  }

  async loadPost(): Promise<void> {
    let post = await DataService.getPostById(this.editPostId);
    if (post) {
      this.title = post.title;
      this.description = post.description;
      this.shopName = post.location;
      this.selectedCategory = post.category;
      this.price = post.price;
      this.rating = post.rating;
      this.selectedTastes = [...post.tags];
      this.uploadedImages = [...post.imageSrcs];
      if (post.latitude !== undefined && post.latitude !== 0) {
        this.locationLat = post.latitude;
        this.locationLng = post.longitude;
        this.hasPickedLocation = true;
        // 优先用已存储的地址，否则反向地理编码
        if (post.locationAddress) {
          this.locationAddress = post.locationAddress;
        } else {
          this.reverseGeocode(post.latitude, post.longitude);
        }
      }
    }
  }

  /** 反向地理编码：经纬度 → 地址文本 */
  async reverseGeocode(lat: number, lng: number): Promise<void> {
    this.isGeocoding = true;
    try {
      let request: geoLocationManager.ReverseGeoCodeRequest = {
        locale: 'zh-Hans',
        latitude: lat,
        longitude: lng,
        maxItems: 1
      };
      geoLocationManager.getAddressesFromLocation(request, (err, data) => {
        this.isGeocoding = false;
        if (!err && data && data.length > 0) {
          this.locationAddress = data[0].placeName || '';
        }
      });
    } catch (_) {
      this.isGeocoding = false;
    }
  }

  // 编辑页内也可以补加图片（从相册）
  async addImagesFromAlbum(): Promise<void> {
    try {
      let options = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = MAX_IMAGES - this.uploadedImages.length;
      let picker = new photoAccessHelper.PhotoViewPicker();
      let result = await picker.select(options);
      if (result.photoUris.length > 0) {
        this.uploadedImages = this.uploadedImages.concat(result.photoUris);
      }
    } catch (_err) {
      // 取消
    }
  }

  removeImage(index: number): void {
    this.uploadedImages.splice(index, 1);
  }

  // 拖拽换位
  moveImage(fromIdx: number, toIdx: number): void {
    if (fromIdx === toIdx || fromIdx < 0 || toIdx < 0 ||
        fromIdx >= this.uploadedImages.length || toIdx >= this.uploadedImages.length) {
      return;
    }
    let moved = this.uploadedImages.splice(fromIdx, 1)[0];
    this.uploadedImages.splice(toIdx, 0, moved);
  }

  starTapped(stars: number): void {
    this.rating = stars;
  }

  openMapPicker(): void {
    // 重置状态，确保返回后 UI 分支重建，Image 组件强制重新加载新截图
    this.hasPickedLocation = false;
    this.snapshotPath = '';
    // 重选时传入当前坐标，地图直接从上次选点附近打开
    if (this.locationLat !== 0 && this.locationLng !== 0) {
      let mapParams: MapPickerRouteParams = { initLat: this.locationLat, initLng: this.locationLng };
      this.getUIContext().getRouter().pushUrl({
        url: 'pages/MapPickerPage',
        params: mapParams
      });
    } else {
      this.getUIContext().getRouter().pushUrl({ url: 'pages/MapPickerPage' });
    }
  }

  async submitPost(): Promise<void> {
    if (this.title.trim() === '') {
      promptAction.showToast({ message: '请输入标题', duration: 2000 });
      return;
    }
    if (this.shopName.trim() === '') {
      promptAction.showToast({ message: '请输入店名', duration: 2000 });
      return;
    }
    if (this.description.trim() === '') {
      promptAction.showToast({ message: '请输入探店体验', duration: 2000 });
      return;
    }
    if (this.isEditMode) {
      await DataService.updatePost(
        this.editPostId, this.title.trim(), this.description.trim(),
        this.uploadedImages, this.shopName.trim(), this.selectedCategory,
        this.price.trim() || '¥--', this.rating, this.selectedTastes,
        this.locationLat, this.locationLng, this.locationAddress.trim()
      );
      router.back();
      promptAction.showToast({ message: '修改成功！', duration: 1200 });
    } else {
      DataService.addPost(
        this.title.trim(), this.description.trim(), this.uploadedImages,
        this.shopName.trim(), this.selectedCategory,
        this.price.trim() || '¥--', this.rating, this.selectedTastes,
        this.locationLat, this.locationLng, this.locationAddress.trim()
      );
      router.back();
      promptAction.showToast({ message: '发布成功！', duration: 1200 });
    }
  }

  toggleTaste(taste: string): void {
    let idx = this.selectedTastes.indexOf(taste);
    if (idx >= 0) {
      this.selectedTastes.splice(idx, 1);
    } else {
      this.selectedTastes.push(taste);
    }
  }

  build() {
    Column() {
      // 顶部栏
      Stack({ alignContent: Alignment.Center }) {
        Row() {
          Text('‹')
            .fontSize('22fp')
            .fontColor('#333')
            .width('40vp')
            .height('48vp')
            .textAlign(TextAlign.Center)
            .onClick(() => this.getUIContext().getRouter().back())
          Blank()
        }
        .width('100%')
        Text(this.isEditMode ? '编辑笔记' : '发布笔记')
          .fontSize('16fp')
          .fontWeight(FontWeight.Medium)
          .fontColor('#000000')
      }
      .width('100%')
      .height('48vp')
      .backgroundColor(Color.White)

      Scroll() {
        Column() {
          // ── 图片区域 ──
          if (this.uploadedImages.length > 0) {
            Row() {
              Text('图片')
                .fontSize('14fp')
                .fontWeight(FontWeight.Medium)
                .fontColor('#182431')
              Blank()
              Text(`${this.uploadedImages.length}/${MAX_IMAGES}`)
                .fontSize('12fp')
                .fontColor('#999')
            }
            .width('100%')
            .margin({ bottom: '6vp' })

            Scroll() {
              Row({ space: '8vp' }) {
                ForEach(this.uploadedImages, (uri: string, index: number) => {
                  Stack({ alignContent: Alignment.TopEnd }) {
                    Image(uri)
                      .width('80vp')
                      .height('80vp')
                      .objectFit(ImageFit.Cover)
                      .borderRadius('8vp')
                      // 拖拽源：放大浮起 + 半透
                      .scale(this.dragSrcIdx === index ? { x: 1.08, y: 1.08 } : { x: 1, y: 1 })
                      .opacity(this.dragSrcIdx === index ? 0.55 : 1)
                      .shadow(this.dragSrcIdx === index ?
                        { radius: 16, color: '#40000000', offsetX: 0, offsetY: 6 } :
                        { radius: 2, color: '#10000000', offsetX: 0, offsetY: 1 })
                      .animation({ duration: 200, curve: Curve.EaseOut })
                      .draggable(true)
                      .onDragStart(() => {
                        this.dragSrcIdx = index;
                      })
                      .onDragEnd(() => {
                        this.dragSrcIdx = -1;
                        this.dragHoverIdx = -1;
                      })
                    // 拖入高亮边框
                    if (this.dragHoverIdx === index && this.dragSrcIdx !== index) {
                      Column()
                        .width('80vp')
                        .height('80vp')
                        .borderRadius('8vp')
                        .border({ width: '2vp', color: '#EB7142', style: BorderStyle.Dashed })
                        .backgroundColor('#18EB7142')
                        .hitTestBehavior(HitTestMode.None)
                      Column()
                        .width('80vp')
                        .height('80vp')
                        .borderRadius('8vp')
                        .border({ width: '2vp', color: '#EB7142', style: BorderStyle.Dashed })
                        .backgroundColor(Color.Transparent)
                        .animation({ duration: 600, curve: Curve.EaseInOut, iterations: -1 })
                        .scale({ x: 1.04, y: 1.04 })
                        .opacity(0.5)
                        .hitTestBehavior(HitTestMode.None)
                    }
                    if (index === 0) {
                      Text('封面')
                        .fontSize('9fp')
                        .fontColor(Color.White)
                        .backgroundColor('#EB7142')
                        .padding({ left: '4vp', right: '4vp', top: '1vp', bottom: '1vp' })
                        .borderRadius({ bottomLeft: '6vp' })
                        .position({ x: 0, y: 0 })
                    }
                    Text('✕')
                      .fontSize('10fp')
                      .fontColor(Color.White)
                      .backgroundColor('#99000000')
                      .borderRadius('10vp')
                      .width('16vp')
                      .height('16vp')
                      .textAlign(TextAlign.Center)
                      .margin({ top: '2vp', right: '2vp' })
                      .onClick(() => this.removeImage(index))
                  }
                  .onDrop(() => {
                    this.moveImage(this.dragSrcIdx, index);
                    this.dragSrcIdx = -1;
                  })
                }, (uri: string) => uri)
                if (this.uploadedImages.length < MAX_IMAGES) {
                  Column() {
                    Text('+').fontSize('24fp').fontColor('#EB7142')
                  }
                  .width('80vp')
                  .height('80vp')
                  .justifyContent(FlexAlign.Center)
                  .border({ width: '1vp', color: '#EB7142', style: BorderStyle.Dashed })
                  .borderRadius('8vp')
                  .backgroundColor('#FFF5F0')
                  .onClick(() => this.addImagesFromAlbum())
                }
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .height('86vp')
            .margin({ bottom: '16vp' })
          }

          // ── 标题 ──
          this.FormLabel('标题')
          TextInput({ text: this.title, placeholder: '给笔记起个标题...' })
            .maxLength(50)
            .onChange((v: string) => { this.title = v; })
            .formInputStyle()

          // ── 正文 ──
          this.FormLabel('探店体验')
          TextArea({ text: this.description, placeholder: '分享你的美食体验...' })
            .maxLength(500)
            .height('100vp')
            .fontSize('14fp')
            .backgroundColor(Color.White)
            .borderRadius('8vp')
            .width('100%')
            .padding('12vp')
            .onChange((v: string) => { this.description = v; })
            .margin({ bottom: '16vp' })

          // ── 类别 ──
          this.FormLabel('类别')
          Row({ space: '8vp' }) {
            ForEach(this.categories, (cat: string) => {
              Text(cat)
                .fontSize('13fp')
                .fontWeight(FontWeight.Medium)
                .padding({ left: '14vp', right: '14vp', top: '6vp', bottom: '6vp' })
                .borderRadius('8vp')
                .fontColor(this.selectedCategory === cat ? '#EB7142' : '#6B6B6B')
                .backgroundColor(this.selectedCategory === cat ? '#FFEEEC' : '#FFFFFF')
                .border({
                  width: '1vp',
                  color: this.selectedCategory === cat ? '#EB7142' : Color.Transparent
                })
                .shadow({ radius: 6, color: '#1A000000', offsetX: 0, offsetY: 2 })
                .onClick(() => { this.selectedCategory = cat; })
            })
          }
          .margin({ bottom: '16vp' })

          // ── 口味 Tag ──
          this.FormLabel('口味')
          Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
            ForEach(TASTE_OPTIONS, (taste: string) => {
              Text(taste)
                .fontSize('12fp')
                .fontColor(this.selectedTastes.indexOf(taste) >= 0 ? '#EB7142' : '#999')
                .backgroundColor(this.selectedTastes.indexOf(taste) >= 0 ? '#FFEEEC' : '#F5F5F5')
                .borderRadius('12vp')
                .border({
                  width: '1vp',
                  color: this.selectedTastes.indexOf(taste) >= 0 ? '#EB7142' : Color.Transparent
                })
                .padding({ left: '12vp', right: '12vp', top: '5vp', bottom: '5vp' })
                .margin({ right: '8vp', bottom: '8vp' })
                .onClick(() => this.toggleTaste(taste))
            })
          }
          .width('100%')
          .margin({ bottom: '16vp' })

          // ── 店名 ──
          this.FormLabel('店名')
          TextInput({ text: this.shopName, placeholder: '如：二食堂三楼·阿婆牛杂' })
            .maxLength(30)
            .onChange((v: string) => { this.shopName = v; })
            .formInputStyle()

          // ── 位置 ──
          this.FormLabel('位置')
          if (this.hasPickedLocation) {
            // 有截图时显示地图预览
            if (this.snapshotPath !== '') {
              Stack({ alignContent: Alignment.Center }) {
                Image('file://' + this.snapshotPath)
                  .width('100%')
                  .height('140vp')
                  .borderRadius('12vp')
                  .objectFit(ImageFit.Cover)
                  .backgroundColor('#F0F0F0')
                Image($r('app.media.location_pin'))
                  .width('24vp')
                  .height('24vp')
                  .translate({ x: 0, y: -12 })
                  .hitTestBehavior(HitTestMode.None)
              }
              .width('100%')
              .height('140vp')
              .margin({ bottom: '8vp' })
            }
            Row({ space: '8vp' }) {
              Text(this.isGeocoding ? '解析地址中…' : (this.locationAddress || '已标记位置'))
                .fontSize('13fp')
                .fontColor(this.isGeocoding ? '#999' : '#555')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              Button('重选')
                .width('60vp')
                .fontSize('12fp')
                .fontColor('#EB7142')
                .height('32vp')
                .backgroundColor('#FFF0EB')
                .borderRadius('8vp')
                .border({ width: '1vp', color: '#EB7142' })
                .padding({ left: '10vp', right: '10vp' })
                .onClick(() => this.openMapPicker())
            }
            .width('100%')
            .margin({ bottom: '16vp' })
          } else {
            // 未选位置：一键定位按钮
            Button() {
              Row({ space: '6vp' }) {
                Image($r('app.media.location'))
                  .width('20vp')
                  .height('20vp')
                  .fillColor(Color.White)
                Text('位置')
                  .fontSize('15fp')
                  .fontWeight(FontWeight.Medium)
                  .fontColor(Color.White)
              }
            }
            .width('100%')
            .height('44vp')
            .backgroundColor('#EB7142')
            .borderRadius('8vp')
            .onClick(() => this.openMapPicker())
            .margin({ bottom: '16vp' })
          }

          // ── 人均价格 ──
          this.FormLabel('人均价格')
          TextInput({ text: this.price, placeholder: '如：¥30' })
            .maxLength(10)
            .onChange((v: string) => { this.price = v; })
            .formInputStyle()

          // ── 星级评分 ──
          this.FormLabel('评分')
          Row({ space: '4vp' }) {
            ForEach([1, 2, 3, 4, 5], (starIndex: number) => {
              Text(this.rating >= starIndex ? '★' : '☆')
                .fontSize('28fp')
                .fontColor(this.rating >= starIndex ? '#FFB800' : '#DDD')
                .onClick(() => this.starTapped(starIndex))
            })
            Text(this.rating > 0 ? `${this.rating}分` : '未评分')
              .fontSize('14fp')
              .fontColor('#999')
              .margin({ left: '8vp' })
          }
          .margin({ bottom: '24vp' })

          // ── 发布按钮 ──
          Button(this.isEditMode ? '保存修改' : '发布笔记')
            .width('100%')
            .height('44vp')
            .fontSize('16fp')
            .fontWeight(FontWeight.Medium)
            .backgroundColor('#EB7142')
            .borderRadius('10vp')
            .margin({ top: '8vp', bottom: '30vp' })
            .onClick(() => this.submitPost())
        }
        .width('100%')
        .padding({ left: '16vp', right: '16vp', top: '12vp' })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .backgroundColor('#FFF9F2')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF9F2')
  }

  @Builder
  FormLabel(label: string) {
    Text(label)
      .fontSize('14fp')
      .fontWeight(FontWeight.Medium)
      .fontColor('#182431')
      .width('100%')
      .margin({ bottom: '6vp' })
  }
}

@Extend(TextInput)
function formInputStyle() {
  .height('42vp')
  .fontSize('14fp')
  .backgroundColor(Color.White)
  .borderRadius('8vp')
  .width('100%')
  .padding({ left: '12vp' })
  .margin({ bottom: '16vp' })
}
