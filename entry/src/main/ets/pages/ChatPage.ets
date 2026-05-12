import { router, promptAction, KeyboardAvoidMode, window } from '@kit.ArkUI';
import { MessageItem } from '../model/FoodPostModel';
import DataService from '../services/DataService';

@Entry
@Component
struct ChatPage {
  @State messages: MessageItem[] = [];
  @State inputText: string = '';
  @State isLoading: boolean = true;
  @State peerName: string = '';
  @State peerAvatar: string = '';
  @State currentUserAvatar: string = '';
  private peerId: string = '';
  private scroller: Scroller = new Scroller();
  private currentUserId: string = '';

  aboutToAppear(): void {
    const params = router.getParams() as Record<string, Object>;
    if (params) {
      this.peerId = params['peerId'] as string;
      this.peerName = params['peerName'] as string;
      this.peerAvatar = (params['peerAvatar'] as string) || '';
    }
    if (!DataService.isLoggedIn()) {
      promptAction.showToast({ message: '请先登录', duration: 2000 });
      router.back();
      return;
    }
    this.currentUserId = DataService.currentUser!.id;
    this.currentUserAvatar = DataService.currentUser!.avatar || '';
    // 键盘避让模式设为压缩模式：底部输入栏随键盘上移，顶部标题栏不动
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.RESIZE);
    // 进入聊天页即清除该会话未读
    this.clearUnread();
    this.loadMessages();

    // 监听键盘弹出，自动将消息列表滚动到底部
    window.getLastWindow(this.getUIContext().getHostContext()).then(win => {
      win.on('keyboardHeightChange', (height: number) => {
        if (height > 0 && this.messages.length > 0) {
          setTimeout(() => {
            this.scroller.scrollEdge(Edge.Bottom);
          }, 200);
        }
      });
    });
  }

  aboutToDisappear(): void {
    // 恢复默认避让模式
    this.getUIContext().setKeyboardAvoidMode(KeyboardAvoidMode.OFFSET);
  }

  async loadMessages(): Promise<void> {
    this.isLoading = true;
    this.messages = await DataService.getMessagesWith(this.peerId);
    this.isLoading = false;
    setTimeout(() => {
      if (this.messages.length > 0) {
        this.scroller.scrollEdge(Edge.Bottom);
      }
    }, 100);
  }

  // 清除当前会话的未读气泡
  clearUnread(): void {
    const unreadKey = `msg_unread_${this.currentUserId}_${this.peerId}`;
    const oldUnread = AppStorage.get<number>(unreadKey) ?? 0;
    if (oldUnread <= 0) return;
    AppStorage.setOrCreate(unreadKey, 0);
    // 从全局会话未读总数中减掉
    const convTotalKey = `msg_conv_badge_${this.currentUserId}`;
    const convTotal = AppStorage.get<number>(convTotalKey) ?? 0;
    AppStorage.setOrCreate(convTotalKey, Math.max(0, convTotal - oldUnread));
    AppStorage.setOrCreate('msg_noti_version', (AppStorage.get<number>('msg_noti_version') ?? 0) + 1);
    AppStorage.setOrCreate('messageVersion', (AppStorage.get<number>('messageVersion') ?? 0) + 1);
  }

  async sendMessage(): Promise<void> {
    const text = this.inputText.trim();
    if (text === '') return;
    try {
      const msg = await DataService.sendMessage(this.peerId, text);
      if (msg) {
        this.messages = [...this.messages, msg];
        this.inputText = '';
        setTimeout(() => {
          this.scroller.scrollEdge(Edge.Bottom);
        }, 100);
      }
    } catch (e) {
      promptAction.showToast({ message: '发送失败，请重试', duration: 2000 });
    }
  }

  formatTime(timestamp: number): string {
    const date = new Date(timestamp);
    const h = date.getHours().toString().padStart(2, '0');
    const m = date.getMinutes().toString().padStart(2, '0');
    return `${h}:${m}`;
  }

  build() {
    Column() {
      // ═══ 顶部标题栏 ═══
      Row() {
        Image($r('app.media.left'))
          .width('24vp')
          .height('24vp')
          .onClick(() => router.back())

        // 对方头像
        Image(this.peerAvatar !== '' ? this.peerAvatar : $r('app.media.default_avatar'))
          .width('32vp')
          .height('32vp')
          .borderRadius('16vp')
          .objectFit(ImageFit.Cover)
          .margin({ left: '10vp' })
          .onClick(() => {
            router.pushUrl({
              url: 'pages/UserProfilePage',
              params: { userId: this.peerId }
            });
          })

        Text(this.peerName)
          .fontSize('16fp')
          .fontWeight(FontWeight.Medium)
          .fontColor('#1A1A1A')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
          .margin({ left: '8vp' })
      }
      .width('100%')
      .height('52vp')
      .padding({ left: '12vp', right: '16vp' })
      .backgroundColor(Color.White)
      .border({ width: { bottom: '0.5vp' }, color: '#F0F0F0' })
      .expandSafeArea([SafeAreaType.KEYBOARD], [SafeAreaEdge.TOP])

      // ═══ 消息列表 ═══
      if (this.isLoading) {
        Column() {
          LoadingProgress()
            .width('32vp')
            .height('32vp')
            .color('#EB7142')
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.messages.length === 0) {
        Column() {
          Image($r('app.media.noMessage'))
            .width('80vp')
            .height('80vp')
            .objectFit(ImageFit.Contain)
          Text('还没有消息，打个招呼吧~')
            .fontSize('14fp')
            .fontColor('#BFBFBF')
            .margin({ top: '12vp' })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Scroll(this.scroller) {
          Column({ space: '12vp' }) {
            ForEach(this.messages, (msg: MessageItem) => {
              this.MessageBubble(msg)
            }, (msg: MessageItem) => msg.id)
          }
          .width('100%')
          .padding({ left: '16vp', right: '16vp', top: '16vp', bottom: '8vp' })
          .alignItems(HorizontalAlign.Start)
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }

      // ═══ 底部输入栏 ═══
      Row({ space: '10vp' }) {
        TextInput({ placeholder: '输入消息...', text: this.inputText })
          .layoutWeight(1)
          .height('40vp')
          .fontSize('14fp')
          .backgroundColor('#F5F5F5')
          .borderRadius('20vp')
          .padding({ left: '16vp', right: '16vp' })
          .onChange((value: string) => {
            this.inputText = value;
          })
          .onSubmit(() => {
            this.sendMessage();
          })

        Button('发送')
          .height('40vp')
          .width('60vp')
          .fontSize('14fp')
          .fontColor(Color.White)
          .backgroundColor(this.inputText.trim() !== '' ? '#EB7142' : '#D9D9D9')
          .borderRadius('20vp')
          .onClick(() => this.sendMessage())
      }
      .width('100%')
      .padding({ left: '16vp', right: '16vp', top: '10vp', bottom: '16vp' })
      .backgroundColor(Color.White)
      .border({ width: { top: '0.5vp' }, color: '#F0F0F0' })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F5F5')
  }

  @Builder
  MessageBubble(msg: MessageItem) {
    Row() {
      if (msg.fromUserId !== this.currentUserId) {
        this.AvatarComponent(this.peerAvatar, this.peerName, this.peerId)
        Column() {
          Text(msg.content)
            .fontSize('15fp')
            .fontColor('#333333')
            .padding({ left: '14vp', right: '14vp', top: '10vp', bottom: '10vp' })
            .borderRadius('16vp')
            .backgroundColor(Color.White)
            .constraintSize({ maxWidth: '220vp' })

          Text(this.formatTime(msg.timestamp))
            .fontSize('10fp')
            .fontColor('#BFBFBF')
            .margin({ top: '4vp' })
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: '8vp' })
        Blank()
      } else {
        Blank()
        Column() {
          Text(msg.content)
            .fontSize('15fp')
            .fontColor(Color.White)
            .padding({ left: '14vp', right: '14vp', top: '10vp', bottom: '10vp' })
            .borderRadius('16vp')
            .backgroundColor('#EB7142')
            .constraintSize({ maxWidth: '220vp' })

          Text(this.formatTime(msg.timestamp))
            .fontSize('10fp')
            .fontColor('#BFBFBF')
            .margin({ top: '4vp' })
        }
        .alignItems(HorizontalAlign.End)
        .margin({ right: '8vp' })
        this.AvatarComponent(this.currentUserAvatar, DataService.currentUser?.nickname || '我', this.currentUserId)
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  AvatarComponent(avatarUrl: string, name: string, userId?: string) {
    Stack() {
      Image(avatarUrl !== '' ? avatarUrl : $r('app.media.default_avatar'))
        .width('36vp')
        .height('36vp')
        .borderRadius('18vp')
        .objectFit(ImageFit.Cover)
    }
    .onClick(() => {
      if (userId) {
        router.pushUrl({
          url: 'pages/UserProfilePage',
          params: { userId: userId }
        });
      }
    })
  }
}
