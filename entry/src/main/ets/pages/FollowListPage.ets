import { router, promptAction } from '@kit.ArkUI';
import { UserClass } from '../model/FoodPostModel';
import DataService from '../services/DataService';

@Entry
@Component
struct FollowListPage {
  @State followees: UserClass[] = [];
  @State isLoading: boolean = true;

  aboutToAppear(): void {
    this.loadFollowees();
  }

  async loadFollowees(): Promise<void> {
    this.isLoading = true;
    if (!DataService.isLoggedIn()) {
      this.isLoading = false;
      return;
    }
    const list = await DataService.getFolloweesOfUser(DataService.currentUser!.id);
    this.followees = list;
    this.isLoading = false;
  }

  async unfollow(user: UserClass): Promise<void> {
    await DataService.unfollowUser(user.id);
    promptAction.showToast({ message: '已取消关注', duration: 1500 });
    // 从列表中移除
    this.followees = this.followees.filter((f) => f.id !== user.id);
  }

  @Builder
  FolloweeItem(user: UserClass) {
    Row() {
      // 头像
      Image(user.avatar ? user.avatar : $r('app.media.default_avatar'))
        .width('48vp')
        .height('48vp')
        .borderRadius('24vp')
        .objectFit(ImageFit.Cover)

      // 信息
      Column() {
        Text(user.displayName())
          .fontSize('15fp')
          .fontWeight(FontWeight.Medium)
          .fontColor('#1A1A1A')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (user.bio) {
          Text(user.bio)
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

      // 取消关注按钮
      Button('取消关注')
        .fontSize('12fp')
        .fontWeight(FontWeight.Medium)
        .fontColor('#8C8C8C')
        .height('28vp')
        .padding({ left: '12vp', right: '12vp' })
        .border({
          width: '1vp',
          color: '#D9D9D9',
          radius: '14vp'
        })
        .onClick(() => {
          this.unfollow(user);
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding('14vp')
    .backgroundColor(Color.White)
    .borderRadius('12vp')
    .margin({ left: '16vp', right: '16vp', top: '6vp' })
    .onClick(() => {
      AppStorage.setOrCreate('targetUserId', user.id);
      router.pushUrl({
        url: 'pages/UserProfilePage',
        params: { userId: user.id }
      });
    })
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
        Text('关注')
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
      } else if (this.followees.length === 0) {
        Column() {
          Image($r('app.media.record'))
            .width('80vp')
            .height('80vp')
            .opacity(0.4)
          Text('还没有关注任何人')
            .fontSize('14fp')
            .fontColor('#999')
            .margin({ top: '12vp' })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: '4vp' }) {
          ForEach(this.followees, (user: UserClass) => {
            ListItem() {
              this.FolloweeItem(user)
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
