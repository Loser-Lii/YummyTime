import { router } from '@kit.ArkUI';
import { FollowNotification } from '../model/FoodPostModel';
import DataService from '../services/DataService';

@Entry
@Component
struct NewFollowersPage {
  @State follows: FollowNotification[] = [];

  aboutToAppear(): void {
    this.loadData();
  }

  private loadData(): void {
    const key = `msg_follow_list_${DataService.currentUser!.id}`;
    const raw: string = AppStorage.get<string>(key) ?? '[]';
    try {
      this.follows = JSON.parse(raw) as FollowNotification[];
    } catch (_) {
      this.follows = [];
    }
  }

  private formatTime(ts: number): string {
    const now = Date.now();
    const diff = now - ts;
    if (diff < 60000) return '刚刚';
    if (diff < 3600000) return `${Math.floor(diff / 60000)}分钟前`;
    if (diff < 86400000) return `${Math.floor(diff / 3600000)}小时前`;
    if (diff < 172800000) return '昨天';
    if (diff < 604800000) return `${Math.floor(diff / 86400000)}天前`;
    const d = new Date(ts);
    return `${d.getMonth() + 1}/${d.getDate()}`;
  }

  private avatarChar(name: string): string {
    return name.charAt(0).toUpperCase();
  }

  build() {
    Column() {
      // 顶栏
      Row() {
        Image($r('app.media.left'))
          .width('24vp').height('24vp')
          .margin({ left: '16vp' })
          .onClick(() => router.back())
        Text('新增关注')
          .fontSize('18fp').fontWeight(FontWeight.Bold).fontColor('#1A1A1A')
          .layoutWeight(1).textAlign(TextAlign.Center)
          .margin({ right: '40vp' })
      }
      .width('100%').height('56vp').backgroundColor('#FFF9F2')

      if (this.follows.length === 0) {
        Column() {
          Image($r('app.media.account'))
            .width('60vp').height('60vp').opacity(0.15)
          Text('暂无新增关注')
            .fontSize('14fp').fontColor('#BFBFBF')
            .margin({ top: '16vp' })
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: '1vp' }) {
          ForEach(this.follows, (item: FollowNotification, idx: number) => {
            ListItem() {
              Row() {
                // 头像（点击跳转主页）
                Column() {
                  if (item.fromUserAvatar !== '') {
                    Image(item.fromUserAvatar)
                      .width('44vp').height('44vp')
                      .borderRadius('22vp')
                      .objectFit(ImageFit.Cover)
                  } else {
                    Text(this.avatarChar(item.fromUserName))
                      .fontSize('18fp').fontColor(Color.White).fontWeight(FontWeight.Bold)
                      .width('44vp').height('44vp')
                      .borderRadius('22vp')
                      .backgroundColor('#EB7142')
                      .textAlign(TextAlign.Center).lineHeight('44vp')
                  }
                }
                .onClick(() => {
                  if (item.fromUserId) {
                    router.pushUrl({
                      url: 'pages/UserProfilePage',
                      params: { userId: item.fromUserId }
                    });
                  }
                })

                // 中间
                Column({ space: '3vp' }) {
                  Text(item.fromUserName)
                    .fontSize('15fp').fontWeight(FontWeight.Medium).fontColor('#1A1A1A')

                  Row({ space: '3vp' }) {
                    Image($r('app.media.person'))
                      .width('13vp').height('13vp')
                      .fillColor('#4A90D9')
                    Text('关注了你')
                      .fontSize('12fp').fontColor('#999')
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                .margin({ left: '12vp' })

                // 时间
                Text(this.formatTime(item.timestamp))
                  .fontSize('11fp').fontColor('#BFBFBF')
                  .alignSelf(ItemAlign.Start)
                  .margin({ top: '4vp' })
              }
              .width('100%')
              .padding({ left: '16vp', right: '16vp', top: '14vp', bottom: '14vp' })
              .backgroundColor(Color.White)
            }
            .onClick(() => {
              // 跳转到用户主页
              if (item.fromUserId) {
                router.pushUrl({
                  url: 'pages/UserProfilePage',
                  params: { userId: item.fromUserId, userName: item.fromUserName }
                });
              }
            })
          }, (item: FollowNotification) => item.id)
        }
        .width('100%')
        .layoutWeight(1)
        .backgroundColor('#F5F5F5')
      }
    }
    .width('100%').height('100%').backgroundColor('#F5F5F5')
  }
}
