import { router } from '@kit.ArkUI';
import { LikeNotification } from '../model/FoodPostModel';
import DataService from '../services/DataService';

@Entry
@Component
struct LikesReceivedPage {
  @State likes: LikeNotification[] = [];

  aboutToAppear(): void {
    this.loadData();
  }

  private loadData(): void {
    const key = `msg_like_list_${DataService.currentUser!.id}`;
    const raw: string = AppStorage.get<string>(key) ?? '[]';
    try {
      this.likes = JSON.parse(raw) as LikeNotification[];
    } catch (_) {
      this.likes = [];
    }
  }

  /** 相对时间格式化 */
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

  /** 获取昵称首字母 */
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
        Text('收到的赞')
          .fontSize('18fp').fontWeight(FontWeight.Bold).fontColor('#1A1A1A')
          .layoutWeight(1).textAlign(TextAlign.Center)
          .margin({ right: '40vp' })
      }
      .width('100%').height('56vp').backgroundColor('#FFF9F2')

      if (this.likes.length === 0) {
        Column() {
          Image($r('app.media.like'))
            .width('60vp').height('60vp').opacity(0.15)
          Text('暂无收到的赞')
            .fontSize('14fp').fontColor('#BFBFBF')
            .margin({ top: '16vp' })
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: '1vp' }) {
          ForEach(this.likes, (item: LikeNotification, idx: number) => {
            ListItem() {
              Row() {
                // 用户头像（点击跳转主页）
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

                // 中间信息
                Column({ space: '3vp' }) {
                  Row() {
                    Text(item.fromUserName)
                      .fontSize('15fp').fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
                      .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  }

                  Row({ space: '3vp' }) {
                    if (item.targetType === 'post') {
                      Image($r('app.media.like'))
                        .width('13vp').height('13vp')
                        .fillColor('#EB7142')
                      Text('赞了你的笔记')
                        .fontSize('12fp').fontColor('#999')
                    } else {
                      Image($r('app.media.like'))
                        .width('13vp').height('13vp')
                        .fillColor('#EB7142')
                      Text('赞了你的评论')
                        .fontSize('12fp').fontColor('#999')
                    }
                  }

                  Text(item.targetTitle)
                    .fontSize('13fp').fontColor('#666')
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .constraintSize({ maxWidth: '220vp' })
                    .backgroundColor('#F5F5F5')
                    .borderRadius('4vp')
                    .padding({ left: '6vp', right: '6vp', top: '2vp', bottom: '2vp' })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                .margin({ left: '12vp' })

                // 右侧时间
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
              // 跳转到帖子详情
              if (item.targetPostId) {
                router.pushUrl({
                  url: 'pages/PostDetailPage',
                  params: { postId: item.targetPostId }
                });
              }
            })
          }, (item: LikeNotification) => item.id)
        }
        .width('100%')
        .layoutWeight(1)
        .backgroundColor('#F5F5F5')
      }
    }
    .width('100%').height('100%').backgroundColor('#F5F5F5')
  }
}
