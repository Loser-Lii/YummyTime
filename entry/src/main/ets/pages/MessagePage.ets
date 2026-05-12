import { router } from '@kit.ArkUI';
import { ConversationItem } from '../model/FoodPostModel';
import DataService from '../services/DataService';

// ── 通知分组模型 ──
class NotificationGroup {
  type: 'like' | 'follow' | 'comment';
  icon: ResourceStr;
  bgColor: string;
  label: string;
  targetPage: string;

  constructor(
    type: 'like' | 'follow' | 'comment',
    icon: ResourceStr,
    bgColor: string,
    label: string,
    targetPage: string
  ) {
    this.type = type;
    this.icon = icon;
    this.bgColor = bgColor;
    this.label = label;
    this.targetPage = targetPage;
  }
}

@Component
export default struct MessagePage {
  @Consume('pageRefreshToken') @Watch('onPageShowSync') refreshToken: number = 0;
  @StorageLink('messageVersion') @Watch('onPageShowSync') messageVersion: number = 0;
  @State isRefreshing: boolean = false;
  @State conversations: ConversationItem[] = [];
  @State isLoading: boolean = true;
  @State isSearching: boolean = false;
  @State searchKeyword: string = '';
  /** 递增时通过 .key() 强制 QuickActions Row 重建，角标重新取值 */
  @State notiRefreshKey: number = 0;
  /** 三个入口的未读角标 —— 严格模仿 MainPage 用 @State 驱动 UI 响应式刷新 */
  @State likeBadge: number = 0;
  @State followBadge: number = 0;
  @State commentBadge: number = 0;
  /** 已点击（已读）的会话 peerId 集合，点击即加入，角标立即消失 */
  @State readPeerIds: Set<string> = new Set();
  private isFirstAppear: boolean = true;
  private notiGroups: NotificationGroup[] = [];
  private searchDebounceTimer: number = -1;

  // ── 通知 AppStorage Key（按当前用户隔离） ──
  private likeListKey(): string { return `msg_like_list_${DataService.currentUser!.id}`; }
  private likeTotalKey(): string { return `msg_like_total_${DataService.currentUser!.id}`; }
  private likeSeenKey(): string { return `msg_like_seen_${DataService.currentUser!.id}`; }
  private followListKey(): string { return `msg_follow_list_${DataService.currentUser!.id}`; }
  private followTotalKey(): string { return `msg_follow_total_${DataService.currentUser!.id}`; }
  private followSeenKey(): string { return `msg_follow_seen_${DataService.currentUser!.id}`; }
  private commentListKey(): string { return `msg_comment_list_${DataService.currentUser!.id}`; }
  private commentTotalKey(): string { return `msg_comment_total_${DataService.currentUser!.id}`; }
  private commentSeenKey(): string { return `msg_comment_seen_${DataService.currentUser!.id}`; }

  aboutToAppear(): void {
    this.initNotiGroups();
    this.refreshNotiBadges();
    this.onActivated();
    this.notiRefreshKey++;
  }

  /** 切回页面时刷新数据 */
  onPageShowSync(): void {
    if (this.isFirstAppear) {
      this.isFirstAppear = false;
      return;
    }
    this.refreshNotiBadges();
    this.onActivated();
    // 每次切回都递增 key，强制 QuickActions Row 重建取最新角标
    this.notiRefreshKey++;
  }

  private onActivated(): void {
    this.loadConversations();
  }

  /** 获取消息 icon 的通知增量 */
  getUnread(type: string): number {
    if (!DataService.isLoggedIn()) return 0;
    switch (type) {
      case 'like': {
        const total = AppStorage.get<number>(this.likeTotalKey()) ?? 0;
        const seen  = AppStorage.get<number>(this.likeSeenKey())  ?? 0;
        return Math.max(0, total - seen);
      }
      case 'follow': {
        const total = AppStorage.get<number>(this.followTotalKey()) ?? 0;
        const seen  = AppStorage.get<number>(this.followSeenKey())  ?? 0;
        return Math.max(0, total - seen);
      }
      case 'comment': {
        const total = AppStorage.get<number>(this.commentTotalKey()) ?? 0;
        const seen  = AppStorage.get<number>(this.commentSeenKey())  ?? 0;
        return Math.max(0, total - seen);
      }
      default:
        return 0;
    }
  }

  /** 刷新三个入口的 @State 角标（模仿 MainPage.refreshBadge） */
  private refreshNotiBadges(): void {
    this.likeBadge = this.getUnread('like');
    this.followBadge = this.getUnread('follow');
    this.commentBadge = this.getUnread('comment');
  }

  /** 将 group.type 映射到对应的 @State 角标变量，供 QuickActions 响应式渲染 */
  private badgeForGroup(group: NotificationGroup): number {
    switch (group.type) {
      case 'like':    return this.likeBadge;
      case 'follow':  return this.followBadge;
      case 'comment': return this.commentBadge;
      default:        return 0;
    }
  }

  /** 点击入口：清零未读 → 跳转子页面 */
  goNotiPage(group: NotificationGroup): void {
    if (!DataService.isLoggedIn()) return;
    switch (group.type) {
      case 'like': {
        const total = AppStorage.get<number>(this.likeTotalKey()) ?? 0;
        AppStorage.setOrCreate(this.likeSeenKey(), total);
        break;
      }
      case 'follow': {
        const total = AppStorage.get<number>(this.followTotalKey()) ?? 0;
        AppStorage.setOrCreate(this.followSeenKey(), total);
        break;
      }
      case 'comment': {
        const total = AppStorage.get<number>(this.commentTotalKey()) ?? 0;
        AppStorage.setOrCreate(this.commentSeenKey(), total);
        break;
      }
    }
    // 清零后刷新全局角标
    AppStorage.setOrCreate('msg_noti_version', (AppStorage.get<number>('msg_noti_version') ?? 0) + 1);
    // 即时刷新本地 @State 角标 + 触发 QuickActions 重建（模仿 MainPage 的 refreshBadge 模式）
    this.refreshNotiBadges();
    this.notiRefreshKey++;
    router.pushUrl({ url: group.targetPage });
  }

  private initNotiGroups(): void {
    this.notiGroups = [
      new NotificationGroup('like',    $r('app.media.newlike'),    '#FFEAE8', '收到的赞',   'pages/LikesReceivedPage'),
      new NotificationGroup('follow',  $r('app.media.person'),    '#E8F1FF', '新增关注',   'pages/NewFollowersPage'),
      new NotificationGroup('comment', $r('app.media.newcomment'), '#ECFAF4', '评论',       'pages/CommentsPage'),
    ];
  }

  // ── 私信 ──
  async loadConversations(): Promise<void> {
    this.isLoading = true;
    if (!DataService.isLoggedIn()) {
      this.conversations = [];
      this.isLoading = false;
      return;
    }
    try {
      this.conversations = await DataService.getConversations();
      this.readPeerIds = new Set();
    } catch (e) {
      console.error('[MessagePage] loadConversations', JSON.stringify(e));
      this.conversations = [];
    }
    this.isLoading = false;
  }

  async handleRefresh(): Promise<void> {
    this.isRefreshing = true;
    try {
      await this.loadConversations();
    } finally {
      this.isRefreshing = false;
    }
  }

  async onSearchConversation(): Promise<void> {
    if (this.searchKeyword.trim() !== '') {
      this.conversations = await DataService.searchConversations(this.searchKeyword.trim());
    } else {
      await this.loadConversations();
    }
  }

  exitSearch(): void {
    this.isSearching = false;
    this.searchKeyword = '';
    if (this.searchDebounceTimer !== -1) {
      clearTimeout(this.searchDebounceTimer);
      this.searchDebounceTimer = -1;
    }
    this.loadConversations();
  }

  formatTime(timestamp: number): string {
    const nowDate = new Date();
    const date = new Date(timestamp);
    const today = new Date(nowDate.getFullYear(), nowDate.getMonth(), nowDate.getDate());
    const yesterday = new Date(today.getTime() - 86400000);
    const msgDate = new Date(date.getFullYear(), date.getMonth(), date.getDate());

    if (msgDate.getTime() === today.getTime()) {
      const h = date.getHours().toString().padStart(2, '0');
      const m = date.getMinutes().toString().padStart(2, '0');
      return `${h}:${m}`;
    }
    if (msgDate.getTime() === yesterday.getTime()) {
      return '昨天';
    }
    if (nowDate.getTime() - timestamp < 7 * 86400000) {
      const days = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'];
      return days[date.getDay()];
    }
    return `${date.getMonth() + 1}/${date.getDate()}`;
  }

  goChat(conv: ConversationItem): void {
    const key = `msg_unread_${DataService.currentUser!.id}_${conv.peerId}`;
    const oldUnread = AppStorage.get<number>(key) ?? 0;
    AppStorage.setOrCreate(key, 0);
    // 从会话未读总数中减去
    const convTotalKey = `msg_conv_badge_${DataService.currentUser!.id}`;
    const convTotal = AppStorage.get<number>(convTotalKey) ?? 0;
    AppStorage.setOrCreate(convTotalKey, Math.max(0, convTotal - oldUnread));
    AppStorage.setOrCreate('msg_noti_version', (AppStorage.get<number>('msg_noti_version') ?? 0) + 1);
    conv.unreadCount = 0;
    const nextRead = new Set(this.readPeerIds);
    nextRead.add(conv.peerId);
    this.readPeerIds = nextRead;
    router.pushUrl({
      url: 'pages/ChatPage',
      params: {
        peerId: conv.peerId,
        peerName: conv.peerName,
        peerAvatar: conv.peerAvatar
      }
    });
  }

  // ═══════════════════ UI ═══════════════════

  build() {
    Column() {
      this.NavBar()
      // 搜索栏（仅在搜索模式下显示）
      if (this.isSearching) {
        this.SearchBar()
      }
      if (!DataService.isLoggedIn()) {
        this.LoginPrompt()
      } else {
        // ── 上方：快捷入口（独立区域） ──
        this.QuickActions()
        // ── 下方：私信列表 / 空状态（撑满剩余空间） ──
        if (this.conversations.length > 0) {
          Refresh({ refreshing: $$this.isRefreshing }) {
            List({ space: 0 }) {
              ForEach(this.conversations, (conv: ConversationItem) => {
                ListItem() { this.ConvItem(conv) }
              }, (conv: ConversationItem) => conv.peerId)
            }
            .width('100%')
            .scrollBar(BarState.Off)
            .edgeEffect(EdgeEffect.Spring)
          }
          .onRefreshing(() => this.handleRefresh())
          .layoutWeight(1)
        } else if (!this.isLoading) {
          Column() {
            Image($r('app.media.noMessage')).width('80vp').height('60vp').objectFit(ImageFit.Contain)
            Text('暂无消息').fontSize('14fp').fontColor('#BFBFBF').margin({ top: '12vp' })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .padding({ bottom: '80vp' })
        } else {
          Column().layoutWeight(1)
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF9F2')
  }

  // ── 导航栏 ──
  @Builder NavBar() {
    Row() {
      Blank()
      Text('消息')
        .fontSize('18fp')
        .fontWeight(FontWeight.Bold)
        .fontColor('#1A1A1A')
      Blank()
      Image($r('app.media.search'))
        .width('22vp')
        .height('22vp')
        .margin({ right: '4vp' })
        .onClick(() => {
          this.isSearching = !this.isSearching;
          if (!this.isSearching) {
            this.exitSearch();
          }
        })
    }
    .width('100%')
    .height('52vp')
    .padding({ left: '16vp', right: '16vp' })
    .backgroundColor('#FFF9F2')
  }

  // ── 未登录 ──
  @Builder LoginPrompt() {
    Column() {
      Image($r('app.media.noMessage')).width(80).height(80).objectFit(ImageFit.Contain)
      Text('请先登录').fontSize('14fp').fontColor('#999').margin({ top: 12 })
    }
    .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
  }

  // ── 快捷入口（3 列） ──
  @Builder QuickActions() {
    Row({ space: '22vp' }) {
      ForEach(this.notiGroups, (group: NotificationGroup) => {
        Column({ space: '6vp' }) {
          Stack() {
            Column()
              .width('44vp').height('44vp')
              .borderRadius('12vp')
              .backgroundColor(group.bgColor)
            Image(group.icon).width('24vp').height('24vp')
            if (this.badgeForGroup(group) > 0) {
              Column() {
                Text(this.badgeForGroup(group).toString())
                  .fontSize('10fp')
                  .fontColor(Color.White)
                  .fontWeight(FontWeight.Bold)
              }
              .constraintSize({ minWidth: '18vp' })
              .height('18vp')
              .borderRadius('9vp')
              .backgroundColor('#FF3B30')
              .justifyContent(FlexAlign.Center)
              .alignItems(HorizontalAlign.Center)
              .padding({ left: '3vp', right: '3vp' })
              .position({ x: '30vp', y: '-6vp' })
            }
          }
          Text(group.label).fontSize('12fp').fontColor('#666').fontWeight(FontWeight.Medium)
        }
        .alignItems(HorizontalAlign.Center)
        .onClick(() => this.goNotiPage(group))
      })
    }
    .width('100%')
    .justifyContent(FlexAlign.SpaceEvenly)
    .padding({ top: '8vp', bottom: '12vp', left: '8vp', right: '8vp' })
    .key(`qa_${this.notiRefreshKey}`)
  }

  // ── 搜索栏 ──
  @Builder SearchBar() {
    Row() {
      Image($r('app.media.search'))
        .width('18vp')
        .height('18vp')
        .margin({ left: '12vp' })
      TextInput({ placeholder: '搜索会话用户名...' })
        .height('36vp')
        .layoutWeight(1)
        .backgroundColor(Color.Transparent)
        .fontSize('14fp')
        .placeholderColor('#99182431')
        .onChange((value: string) => {
          this.searchKeyword = value;
          if (value === '') {
            this.loadConversations();
            return;
          }
          if (this.searchDebounceTimer !== -1) {
            clearTimeout(this.searchDebounceTimer);
          }
          this.searchDebounceTimer = setTimeout(() => {
            this.onSearchConversation();
          }, 300);
        })
        .onSubmit(() => {
          if (this.searchDebounceTimer !== -1) {
            clearTimeout(this.searchDebounceTimer);
            this.searchDebounceTimer = -1;
          }
          this.onSearchConversation();
        })
      if (this.searchKeyword !== '') {
        Image($r('sys.media.ohos_ic_public_cancel'))
          .width('16vp')
          .height('16vp')
          .margin({ right: '10vp' })
          .fillColor('#99182431')
          .onClick(() => {
            this.searchKeyword = '';
            this.loadConversations();
          })
      }
    }
    .width('92%')
    .height('36vp')
    .backgroundColor(Color.White)
    .borderRadius('22vp')
    .border({ width: '1vp', color: '#EB7142' })
    .margin({ left: '16vp', right: '16vp', bottom: '10vp', top: '4vp' })
  }

  // ── 单条私信 ──
  @Builder ConvItem(conv: ConversationItem) {
    Row() {
      if (conv.peerAvatar !== '') {
        Image(conv.peerAvatar)
          .width('50vp').height('50vp')
          .borderRadius('25vp')
          .objectFit(ImageFit.Cover)
      } else {
        Text(conv.peerName.charAt(0).toUpperCase())
          .fontSize('20fp').fontColor(Color.White).fontWeight(FontWeight.Bold)
          .width('50vp').height('50vp')
          .borderRadius('25vp')
          .backgroundColor('#EB7142')
          .textAlign(TextAlign.Center).lineHeight('50vp')
      }
      Column() {
        Text(conv.peerName)
          .fontSize('15fp').fontWeight(FontWeight.Medium).fontColor('#1A1A1A')
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
        Text(conv.lastContent)
          .fontSize('13fp').fontColor('#BFBFBF')
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
          .margin({ top: '4vp' })
      }
      .alignItems(HorizontalAlign.Start).layoutWeight(1).margin({ left: '12vp' })
      Column({ space: '8vp' }) {
        Text(this.formatTime(conv.lastTimestamp)).fontSize('11fp').fontColor('#BFBFBF')
        if (conv.unreadCount > 0 && !this.readPeerIds.has(conv.peerId)) {
          Column() {
            Text(conv.unreadCount > 99 ? '99+' : conv.unreadCount.toString())
              .fontSize('10fp')
              .fontColor(Color.White)
              .fontWeight(FontWeight.Bold)
          }
          .constraintSize({ minWidth: '18vp' })
          .height('18vp')
          .borderRadius('9vp')
          .backgroundColor('#FF3B30')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .padding({ left: '5vp', right: '5vp' })
        }
      }
      .alignItems(HorizontalAlign.End)
    }
    .width('100%')
    .padding({ left: '16vp', right: '16vp', top: '14vp', bottom: '14vp' })
    .backgroundColor('#FFF9F2')
    .onClick(() => this.goChat(conv))
    .border({ width: { bottom: '0.5vp' }, color: '#F5F0EB' })
  }
}
