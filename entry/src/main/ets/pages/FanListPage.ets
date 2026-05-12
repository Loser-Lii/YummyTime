import { router, promptAction } from '@kit.ArkUI';
import { UserClass } from '../model/FoodPostModel';
import DataService from '../services/DataService';

@Entry
@Component
struct FanListPage {
  @State fans: UserClass[] = [];
  @State followStatus: Map<string, boolean> = new Map();       // 当前用户是否关注了该粉丝
  @State mutualStatus: Map<string, boolean> = new Map();       // 是否互相关注
  @State isLoading: boolean = true;

  aboutToAppear(): void {
    this.loadFans();
  }

  async loadFans(): Promise<void> {
    this.isLoading = true;
    if (!DataService.isLoggedIn()) {
      this.isLoading = false;
      return;
    }
    const list = await DataService.getFansOfUser(DataService.currentUser!.id);
    this.fans = list;
    // 批量查询每个粉丝的关注状态
    for (const fan of list) {
      const following = await DataService.isFollowing(fan.id);
      const mutual = await DataService.isMutualFollow(fan.id);
      this.followStatus.set(fan.id, following);
      this.mutualStatus.set(fan.id, mutual);
    }
    this.isLoading = false;
  }

  /** 回关 / 取消关注 */
  async toggleFollow(fan: UserClass): Promise<void> {
    const isFollowing = this.followStatus.get(fan.id) ?? false;
    if (isFollowing) {
      await DataService.unfollowUser(fan.id);
      this.followStatus.set(fan.id, false);
      this.mutualStatus.set(fan.id, false);
      promptAction.showToast({ message: '已取消关注', duration: 1500 });
    } else {
      await DataService.followUser(fan.id);
      this.followStatus.set(fan.id, true);
      // 重新检查是否互关
      const mutual = await DataService.isMutualFollow(fan.id);
      this.mutualStatus.set(fan.id, mutual);
      promptAction.showToast({ message: mutual ? '互相关注' : '已关注', duration: 1500 });
    }
    // 刷新粉丝列表（粉丝数可能变化）
    await this.loadFans();
  }

  @Builder
  FanItem(fan: UserClass) {
    Row() {
      // 头像
      Image(fan.avatar ? fan.avatar : $r('app.media.default_avatar'))
        .width('48vp')
        .height('48vp')
        .borderRadius('24vp')
        .objectFit(ImageFit.Cover)

      // 信息
      Column() {
        Text(fan.displayName())
          .fontSize('15fp')
          .fontWeight(FontWeight.Medium)
          .fontColor('#1A1A1A')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (fan.bio) {
          Text(fan.bio)
            .fontSize('12fp')
            .fontColor('#999')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ top: '2vp' })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: '12vp' })

      // 操作按钮
      Button(this.getButtonText(fan))
        .fontSize('12fp')
        .fontWeight(FontWeight.Medium)
        .fontColor(this.getButtonColor(fan))
        .backgroundColor(this.getButtonBgColor(fan))
        .height('28vp')
        .padding({ left: '12vp', right: '12vp' })
        .border({
          width: '1vp',
          color: this.getButtonBorderColor(fan),
          radius: '14vp'
        })
        .onClick(() => {
          this.toggleFollow(fan);
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding('14vp')
    .backgroundColor(Color.White)
    .borderRadius('12vp')
    .margin({ left: '16vp', right: '16vp', top: '6vp' })
    .onClick(() => {
      AppStorage.setOrCreate('targetUserId', fan.id);
      router.pushUrl({
        url: 'pages/UserProfilePage',
        params: { userId: fan.id }
      });
    })
  }

  getButtonText(fan: UserClass): string {
    const mutual = this.mutualStatus.get(fan.id) ?? false;
    const following = this.followStatus.get(fan.id) ?? false;
    if (mutual) return '互相关注';
    if (following) return '已关注';
    return '回关';
  }

  getIsActive(fan: UserClass): boolean {
    const mutual = this.mutualStatus.get(fan.id) ?? false;
    const following = this.followStatus.get(fan.id) ?? false;
    return !mutual && !following;
  }

  getButtonColor(fan: UserClass): string {
    return this.getIsActive(fan) ? '#EB7142' : '#8C8C8C';
  }

  getButtonBgColor(fan: UserClass): ResourceColor {
    return Color.Transparent;
  }

  getButtonBorderColor(fan: UserClass): string {
    return this.getIsActive(fan) ? '#EB7142' : '#D9D9D9';
  }

  build() {
    Column() {
      // 顶栏
      Row() {
        Image($r('app.media.left'))
          .width('24vp')
          .height('24vp')
          .margin({ left: '16vp' })
          .onClick(() => {
            router.back();
          })
        Text('粉丝')
          .fontSize('18fp')
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A')
          .layoutWeight(1)
          .textAlign(TextAlign.Center)
          .margin({ right: '40vp' })
      }
      .width('100%')
      .height('56vp')
      .backgroundColor(Color.White)

      // 列表
      if (this.isLoading) {
        Column() {
          LoadingProgress()
            .width('40vp')
            .height('40vp')
            .color('#007DFF')
          Text('加载中...')
            .fontSize('14fp')
            .fontColor('#999')
            .margin({ top: '12vp' })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.fans.length === 0) {
        Column() {
          Image($r('app.media.record'))
            .width('80vp')
            .height('80vp')
            .opacity(0.4)
          Text('还没有粉丝')
            .fontSize('14fp')
            .fontColor('#999')
            .margin({ top: '12vp' })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: '4vp' }) {
          ForEach(this.fans, (fan: UserClass) => {
            ListItem() {
              this.FanItem(fan)
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .padding({ top: '6vp', bottom: '16vp' })
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }
}
