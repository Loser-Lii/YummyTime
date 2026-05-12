import { router } from '@kit.ArkUI';
import ExplorePage from './ExplorePage';
import MapPage from './MapPage';
import MessagePage from './MessagePage';
import MinePage from './MinePage';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { cameraPicker } from '@kit.CameraKit';
import { common } from '@kit.AbilityKit';
import DataService from '../services/DataService';

const PUBLISH_INDEX: number = 2;
const MAX_IMAGES: number = 9;

@Entry
@Component
struct MainPage {
  @State currentIndex: number = 0;
  @State publishPressed: boolean = false;
  @State showSheet: boolean = false;
  @State sheetBgOpacity: number = 0;
  @State sheetSlideY: number = 400;
  private tabsController: TabsController = new TabsController();
  @Provide('pageRefreshToken') refreshToken: number = 0;

  /** 消息 TabContent.key() 版本号，递增时强制 Tabs 重建消息 Tab 及其 tabBar */
  @State msgTabVersion: number = 0;
  /** 当前的角标数值，在生命周期中重新计算 */
  @State msgBadge: number = 0;

  // ── 每次回到本页都重新计算角标 + 强制刷新 tabBar ──
  onPageShow(): void {
    this.refreshToken++;
    this.refreshBadge();
    AppStorage.setOrCreate('statsVersion', (AppStorage.get<number>('statsVersion') ?? 0) + 1);
    const targetTab = AppStorage.get<number>('switchToTab');
    if (targetTab !== undefined && targetTab !== null) {
      this.currentIndex = targetTab;
      this.tabsController.changeIndex(targetTab);
      AppStorage.setOrCreate('switchToTab', -1);
    }
  }

  aboutToAppear(): void {
    this.refreshBadge();
  }

  /** 重新计算角标并触发 TabContent 重建 */
  private refreshBadge(): void {
    this.msgBadge = this.sumMsgBadge();
    this.msgTabVersion++;
  }

  // ── Tab Builder ──

  @Builder NormalTab(title: string, index: number) {
    Column() {
      Text(title)
        .fontSize(this.currentIndex === index ? '15fp' : '13fp')
        .fontWeight(this.currentIndex === index ? FontWeight.Medium : FontWeight.Regular)
        .fontColor(this.currentIndex === index ? '#EB7142' : '#999')
        .animation({ duration: 180, curve: Curve.EaseInOut })
    }
    .justifyContent(FlexAlign.Center)
    .size({ width: '100%', height: '56vp' })
    .onClick(() => {
      this.currentIndex = index;
      this.tabsController.changeIndex(index);
    })
  }

  @Builder MessageTab(badgeCount: number) {
    Column() {
      Stack() {
        Text('消息')
          .fontSize(this.currentIndex === 3 ? '15fp' : '13fp')
          .fontWeight(this.currentIndex === 3 ? FontWeight.Medium : FontWeight.Regular)
          .fontColor(this.currentIndex === 3 ? '#EB7142' : '#999')
          .animation({ duration: 180, curve: Curve.EaseInOut })
        if (badgeCount > 0) {
          Column() {
            Text(badgeCount > 99 ? '99+' : badgeCount.toString())
              .fontSize('9fp')
              .fontColor(Color.White)
              .fontWeight(FontWeight.Bold)
          }
          .constraintSize({ minWidth: '14vp' })
          .height('14vp')
          .borderRadius('7vp')
          .backgroundColor('#FF3B30')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .padding({ left: '3vp', right: '3vp' })
          .position({ x: '32vp', y: '-8vp' })
        }
      }
    }
    .justifyContent(FlexAlign.Center)
    .size({ width: '100%', height: '56vp' })
    .onClick(() => {
      this.currentIndex = 3;
      this.tabsController.changeIndex(3);
    })
  }

  @Builder PublishTab() {
    Column() {
      Text('+')
        .fontSize('28fp')
        .fontColor(Color.White)
        .fontWeight(FontWeight.Medium)
        .size({ width: '48vp', height: '36vp' })
        .borderRadius('14vp')
        .backgroundColor(this.publishPressed ? '#E9642F' : '#EB7142')
        .textAlign(TextAlign.Center)
        .shadow(this.publishPressed ?
          { radius: 0, color: '#00000000', offsetX: 0, offsetY: 0 } :
          { radius: 8, color: '#40000000', offsetX: 0, offsetY: 3 })
        .scale(this.publishPressed ? { x: 0.94, y: 0.94 } : { x: 1, y: 1 })
        .animation({ duration: 120, curve: Curve.EaseInOut })
    }
    .justifyContent(FlexAlign.Center)
    .size({ width: '100%', height: '56vp' })
    .hitTestBehavior(HitTestMode.Block)
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.publishPressed = true;
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.publishPressed = false;
        animateTo({ duration: 90, curve: Curve.EaseOut }, () => {
          this.publishPressed = false;
        });
        this.openSheet();
      }
    })
  }

  // ── 角标计算 ──

  private sumMsgBadge(): number {
    if (!DataService.isLoggedIn()) return 0;
    const uid = DataService.currentUser!.id;
    const likeTotal = AppStorage.get<number>(`msg_like_total_${uid}`) ?? 0;
    const likeSeen  = AppStorage.get<number>(`msg_like_seen_${uid}`)  ?? 0;
    const followTotal = AppStorage.get<number>(`msg_follow_total_${uid}`) ?? 0;
    const followSeen  = AppStorage.get<number>(`msg_follow_seen_${uid}`)  ?? 0;
    const commentTotal = AppStorage.get<number>(`msg_comment_total_${uid}`) ?? 0;
    const commentSeen  = AppStorage.get<number>(`msg_comment_seen_${uid}`)  ?? 0;
    const convBadge = AppStorage.get<number>(`msg_conv_badge_${uid}`) ?? 0;
    return Math.max(0, likeTotal - likeSeen) +
      Math.max(0, followTotal - followSeen) +
      Math.max(0, commentTotal - commentSeen) +
      convBadge;
  }

  // ── 底部抽屉动画 ──

  openSheet(): void {
    this.showSheet = true;
    this.sheetBgOpacity = 0;
    this.sheetSlideY = 400;
    animateTo({ duration: 280, curve: Curve.EaseOut }, () => {
      this.sheetBgOpacity = 1;
      this.sheetSlideY = 0;
    });
  }

  closeSheet(): void {
    animateTo({ duration: 220, curve: Curve.EaseIn }, () => {
      this.sheetBgOpacity = 0;
      this.sheetSlideY = 400;
    });
    setTimeout(() => {
      this.showSheet = false;
    }, 250);
  }

  navigateToEdit(uris: string[]): void {
    setTimeout(() => {
      router.pushUrl({
        url: 'pages/CreateEditPostPage',
        params: { imageSrcs: uris }
      });
    }, 280);
  }

  async pickFromAlbum(): Promise<void> {
    this.closeSheet();
    try {
      let options = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
      options.maxSelectNumber = MAX_IMAGES;
      let picker = new photoAccessHelper.PhotoViewPicker();
      let result = await picker.select(options);
      if (result.photoUris.length > 0) {
        this.navigateToEdit(result.photoUris);
      }
    } catch (_err) {
    }
  }

  async pickFromCamera(): Promise<void> {
    this.closeSheet();
    try {
      let context = this.getUIContext().getHostContext() as common.UIAbilityContext;
      let pickerProfile: cameraPicker.PickerProfile = { cameraPosition: 0 };
      let pickerResult = await cameraPicker.pick(context,
        [cameraPicker.PickerMediaType.PHOTO], pickerProfile);
      if (pickerResult.resultUri && pickerResult.resultUri !== '') {
        this.navigateToEdit([pickerResult.resultUri]);
      }
    } catch (_err) {
    }
  }

  goEditWithText(): void {
    this.closeSheet();
    this.navigateToEdit([]);
  }

  build() {
    Stack() {
      Tabs({
        barPosition: BarPosition.End,
        controller: this.tabsController
      }) {
        TabContent() {
          ExplorePage()
        }
        .backgroundColor('#FFF9F2')
        .tabBar(this.NormalTab('发现', 0))

        TabContent() {
          MapPage()
        }
        .backgroundColor('#FFF9F2')
        .tabBar(this.NormalTab('地图', 1))

        TabContent() {}
        .backgroundColor('#FFF9F2')
        .tabBar(this.PublishTab())

        TabContent() {
          MessagePage()
        }
        .backgroundColor('#FFF9F2')
        .tabBar(this.MessageTab(this.msgBadge))
        .key(`msg_${this.msgTabVersion}`)

        TabContent() {
          MinePage()
        }
        .backgroundColor('#FFF9F2')
        .tabBar(this.NormalTab('我', 4))
      }
      .width('100%')
      .backgroundColor('#FFFFFF')
      .barHeight('56vp')
      .barMode(BarMode.Fixed)
      .onChange((index: number) => {
        if (index === PUBLISH_INDEX) {
          return;
        }
        this.currentIndex = index;
        if (index === 3) {
          AppStorage.setOrCreate('messageVersion', (AppStorage.get<number>('messageVersion') ?? 0) + 1);
          this.refreshBadge();
        }
        if (index === 4) {
          AppStorage.setOrCreate('statsVersion', (AppStorage.get<number>('statsVersion') ?? 0) + 1);
        }
      })

      // ── 底部抽屉浮层 ──
      if (this.showSheet) {
        Stack({ alignContent: Alignment.Bottom }) {
          Column()
            .width('100%')
            .height('100%')
            .backgroundColor('#000000')
            .opacity(0.3 * this.sheetBgOpacity)
            .onClick(() => this.closeSheet())

          Column() {
            Row() {
              Text('从相册选择').fontSize('16fp').fontColor('#333').margin({ left: '12vp' })
            }
            .width('100%')
            .padding({ left: '20vp', top: '18vp', bottom: '18vp' })
            .onClick(() => this.pickFromAlbum())

            Divider().height('0.5vp').color('#EEE')

            Row() {
              Text('相机').fontSize('16fp').fontColor('#333').margin({ left: '12vp' })
            }
            .width('100%')
            .padding({ left: '20vp', top: '18vp', bottom: '18vp' })
            .onClick(() => this.pickFromCamera())

            Divider().height('0.5vp').color('#EEE')

            Row() {
              Text('写文字').fontSize('16fp').fontColor('#333').margin({ left: '12vp' })
            }
            .width('100%')
            .padding({ left: '20vp', top: '18vp', bottom: '18vp' })
            .onClick(() => this.goEditWithText())

            Divider().height('6vp').color('#F5F5F5')

            Text('取消')
              .fontSize('16fp')
              .fontColor('#666')
              .width('100%')
              .height('50vp')
              .textAlign(TextAlign.Center)
              .onClick(() => this.closeSheet())
          }
          .width('100%')
          .backgroundColor(Color.White)
          .borderRadius({ topLeft: '12vp', topRight: '12vp' })
          .translate({ x: 0, y: this.sheetSlideY })
        }
        .width('100%')
        .height('100%')
      }
    }
    .width('100%')
    .height('100%')
  }
}
