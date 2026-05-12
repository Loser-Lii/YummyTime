import { router, promptAction } from '@kit.ArkUI';
import { FoodPostClass, UserClass } from '../model/FoodPostModel';
import DataService from '../services/DataService';

@Entry
@Component
export default struct UserProfilePage {
  // ── 目标用户 ──
  @State targetUserId: string = '';
  @State targetUser: UserClass | null = null;

  // ── 关注状态 ──
  @State isFollowing: boolean = false;
  @State isFollowedBy: boolean = false;
  @State isFollowBtnLoading: boolean = false;

  // ── 用户数据展示 ──
  @State hasUser: boolean = false;
  @State userNickname: string = '';
  @State userGender: string = '';
  @State userDepartment: string = '';
  @State userBio: string = '';
  @State userTastes: string[] = [];
  @State userAvatar: string = '';
  @State userPostCount: number = 0;
  @State userLikedCount: number = 0;
  @State userFanCount: number = 0;
  @State userFollowCount: number = 0;
  @State posts: FoodPostClass[] = [];
  @State isRefreshing: boolean = false;
  @State isUserDeleted: boolean = false;

  // ── 是否为自己 ──
  isSelf(): boolean {
    return DataService.isLoggedIn() &&
      this.targetUserId !== '' &&
      this.targetUserId === DataService.currentUser!.id;
  }

  // ── 关注按钮文案 ──
  getFollowBtnText(): string {
    if (this.isFollowing && this.isFollowedBy) return '互相关注';
    if (this.isFollowedBy) return '回关';
    if (this.isFollowing) return '已关注';
    return '关注';
  }

  // ── 关注按钮是否为高亮（橙色）样式 ──
  followButtonActive(): boolean {
    return !this.isFollowing;
  }

  aboutToAppear(): void {
    // 优先从路由参数获取 userId
    const params = router.getParams() as Record<string, Object>;
    if (params && params['userId']) {
      this.targetUserId = params['userId'] as string;
    }
    // 兜底：从 AppStorage 读取
    if (this.targetUserId === '') {
      const stored = AppStorage.get<string>('targetUserId');
      if (stored) {
        this.targetUserId = stored;
      }
    }
    this.loadUserData();
  }

  onPageShow(): void {
    this.loadUserData();
  }

  aboutToDisappear(): void {
    AppStorage.setOrCreate('targetUserId', '');
  }

  // ═══════ 加载用户数据 ═══════
  async loadUserData(): Promise<void> {
    if (this.targetUserId === '') return;
    this.isRefreshing = true;
    try {
      this.targetUser = await DataService.getUserById(this.targetUserId);
      if (this.targetUser) {
        // 检查是否已注销
        if (this.targetUser.deleted) {
          this.isUserDeleted = true;
          this.hasUser = true;
          this.userNickname = '已注销用户';
          this.userGender = '';
          this.userDepartment = '';
          this.userBio = '';
          this.userTastes = [];
          this.userAvatar = '';
          this.userPostCount = this.targetUser.postCount ?? 0;
          this.userLikedCount = this.targetUser.likedCount ?? 0;
          this.userFanCount = this.targetUser.fanCount ?? 0;
          this.userFollowCount = this.targetUser.followCount ?? 0;
          this.posts = [];
          this.isRefreshing = false;
          return;
        }
        this.isUserDeleted = false;
        this.hasUser = true;
        this.userNickname = this.targetUser.displayName();
        this.userGender = this.targetUser.gender;
        this.userDepartment = this.targetUser.department;
        this.userBio = this.targetUser.bio;
        this.userTastes = [...this.targetUser.tastePreferences];
        this.userAvatar = this.targetUser.avatar;
        this.userPostCount = this.targetUser.postCount ?? 0;
        this.userLikedCount = this.targetUser.likedCount ?? 0;
        this.userFanCount = this.targetUser.fanCount ?? 0;
        this.userFollowCount = this.targetUser.followCount ?? 0;
        this.posts = await DataService.getPostsByUser(this.targetUserId);

        if (!this.isSelf()) {
          this.isFollowing = await DataService.isFollowing(this.targetUserId);
          this.isFollowedBy = await DataService.isFollowedBy(this.targetUserId);
        }
      } else {
        this.hasUser = false;
      }
    } catch (e) {
      console.error('[UserProfilePage] loadUserData failed', JSON.stringify(e));
      this.hasUser = false;
    }
    this.isRefreshing = false;
  }

  async handleRefresh(): Promise<void> {
    await this.loadUserData();
  }

  getGenderIcon(): string {
    if (this.userGender === 'male') return '♂';
    if (this.userGender === 'female') return '♀';
    return '';
  }

  // ═══════ 关注/取关（复用 PostDetailPage 逻辑：取关需弹窗确认） ═══════
  async toggleFollow(): Promise<void> {
    if (this.targetUserId === '') return;
    if (!DataService.isLoggedIn()) {
      promptAction.showToast({ message: '请先登录', duration: 2000 });
      return;
    }
    if (this.isFollowing) {
      AlertDialog.show({
        title: '不再关注TA？',
        message: '',
        primaryButton: {
          value: '取消',
          fontColor: '#8C8C8C',
          action: () => {}
        },
        secondaryButton: {
          value: '不再关注',
          fontColor: '#EB7142',
          action: () => {
            this.doUnfollow();
          }
        }
      });
      return;
    }
    await this.doFollow();
  }

  async doFollow(): Promise<void> {
    this.isFollowBtnLoading = true;
    try {
      await DataService.followUser(this.targetUserId);
      this.isFollowing = true;
      this.isFollowedBy = await DataService.isFollowedBy(this.targetUserId);
    } finally {
      this.isFollowBtnLoading = false;
    }
  }

  async doUnfollow(): Promise<void> {
    this.isFollowBtnLoading = true;
    try {
      await DataService.unfollowUser(this.targetUserId);
      this.isFollowing = false;
    } finally {
      this.isFollowBtnLoading = false;
    }
  }

  // ═══════ 跳转私信 ═══════
  goChat(): void {
    if (!DataService.isLoggedIn()) {
      promptAction.showToast({ message: '请先登录', duration: 2000 });
      return;
    }
    router.pushUrl({
      url: 'pages/ChatPage',
      params: {
        peerId: this.targetUserId,
        peerName: this.targetUser?.displayName() ?? '',
        peerAvatar: this.targetUser?.avatar ?? ''
      }
    });
  }

  build() {
    Column() {
      // ── 顶部返回栏 ──
      Row() {
        Image($r('app.media.left'))
          .width('24vp')
          .height('24vp')
          .margin({ left: '16vp' })
          .onClick(() => router.back())
      }
      .width('100%')
      .height('50vp')
      .backgroundColor(Color.White)
      .border({ width: { bottom: '0.5vp' }, color: '#F5F5F5' })

      // ── 用户信息卡片 ──
      Column() {
        Row() {
          // 头像（不可点击，不能编辑他人资料）
          Stack() {
            if (this.hasUser && this.userAvatar !== '') {
              Image(this.userAvatar)
                .width('64vp')
                .height('64vp')
                .borderRadius('32vp')
                .objectFit(ImageFit.Cover)
            } else {
              Image($r('app.media.default_avatar'))
                .width('64vp')
                .height('64vp')
                .borderRadius('32vp')
                .objectFit(ImageFit.Cover)
            }
          }

          // 昵称 + 性别 + 院系 + 口味标签
          Column() {
            Row({ space: '6vp' }) {
              Text(this.isUserDeleted ? '已注销用户' : (this.hasUser ? this.userNickname : '未知用户'))
                .fontSize('18fp')
                .fontWeight(600)
                .fontColor(this.isUserDeleted ? '#CCC' : '#182431')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              if (this.isUserDeleted) {
                Text('已注销')
                  .fontSize('10fp')
                  .fontColor('#FFF')
                  .backgroundColor('#CCC')
                  .borderRadius('4vp')
                  .padding({ left: '6vp', right: '6vp', top: '2vp', bottom: '2vp' })
              } else if (this.hasUser && this.userGender) {
                Text(this.getGenderIcon())
                  .fontSize('15fp')
                  .fontColor(this.userGender === 'male' ? '#007DFF' : '#FF69B4')
                  .fontWeight(600)
              }
            }

            if (this.hasUser && this.userDepartment) {
              Text(this.userDepartment)
                .fontSize('12fp')
                .fontColor('#999')
                .margin({ top: '2vp' })
            }

            if (this.hasUser && this.userTastes.length > 0) {
              Row() {
                ForEach(this.userTastes, (taste: string) => {
                  Text(taste)
                    .fontSize('10fp')
                    .fontColor('#EB7142')
                    .backgroundColor('#FFF3ED')
                    .borderRadius('8vp')
                    .padding({ left: '8vp', right: '8vp', top: '2vp', bottom: '2vp' })
                    .margin({ right: '6vp' })
                })
              }
              .margin({ top: '6vp' })
            }
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .margin({ left: '12vp' })

          // 操作按钮：非自己且未注销时显示关注 + 私信
          if (!this.isSelf() && this.hasUser && !this.isUserDeleted) {
            Button(this.getFollowBtnText())
            .height('28vp')
            .constraintSize({ minWidth: this.isFollowing && this.isFollowedBy ? undefined : '68vp' })
            .fontSize('12fp')
            .fontWeight(FontWeight.Normal)
            .fontColor(this.followButtonActive() ? '#EB7142' : '#8C8C8C')
            .backgroundColor('#FFFFFF')
            .border({
              width: '1vp',
              color: this.followButtonActive() ? '#EB7142' : '#D9D9D9',
              radius: '14vp'
            })
            .padding({ left: '14vp', right: '14vp' })
            .enabled(!this.isFollowBtnLoading)
            .onClick(() => this.toggleFollow())

          if (!this.isSelf() && this.hasUser && !this.isUserDeleted) {
              Button('私信')
                .height('28vp')
                .fontSize('12fp')
                .fontWeight(FontWeight.Medium)
                .fontColor('#EB7142')
                .backgroundColor(Color.Transparent)
                .border({ width: '1vp', color: '#EB7142', radius: '14vp' })
                .padding({ left: '14vp', right: '14vp' })
                .onClick(() => this.goChat())
            }
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)

        // 个性签名（已注销用户不显示）
        if (this.isUserDeleted) {
          Text('该账号已注销')
            .fontSize('13fp')
            .fontColor('#CCC')
            .fontStyle(FontStyle.Italic)
            .width('100%')
            .margin({ top: '10vp' })
        } else if (this.hasUser && this.userBio) {
          Text(this.userBio)
            .fontSize('14fp')
            .fontColor('#555')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .margin({ top: '10vp' })
        }

        Divider()
          .color('#F0F0F0')
          .width('100%')
          .margin({ top: '12vp', bottom: '10vp' })

        // 统计数据（仅展示，不跳转子页面）
        Row() {
          Column() {
            Text(`${this.userPostCount}`)
              .fontSize('16fp')
              .fontWeight(FontWeight.Bold)
              .fontColor('#1A1A1A')
            Text('发帖')
              .fontSize('11fp')
              .fontColor('#999')
              .margin({ top: '2vp' })
          }
          .alignItems(HorizontalAlign.Center)

          Column() {
            Text(`${this.userLikedCount}`)
              .fontSize('16fp')
              .fontWeight(FontWeight.Bold)
              .fontColor('#1A1A1A')
            Text('获赞')
              .fontSize('11fp')
              .fontColor('#999')
              .margin({ top: '2vp' })
          }
          .alignItems(HorizontalAlign.Center)

          Column() {
            Text(`${this.userFanCount}`)
              .fontSize('16fp')
              .fontWeight(FontWeight.Bold)
              .fontColor('#1A1A1A')
            Text('粉丝')
              .fontSize('11fp')
              .fontColor('#999')
              .margin({ top: '2vp' })
          }
          .alignItems(HorizontalAlign.Center)

          Column() {
            Text(`${this.userFollowCount}`)
              .fontSize('16fp')
              .fontWeight(FontWeight.Bold)
              .fontColor('#1A1A1A')
            Text('关注')
              .fontSize('11fp')
              .fontColor('#999')
              .margin({ top: '2vp' })
          }
          .alignItems(HorizontalAlign.Center)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceAround)
      }
      .width('100%')
      .padding({ top: '14vp', bottom: '14vp', left: '16vp', right: '16vp' })
      .backgroundColor(Color.White)
      .borderRadius('16vp')
      .margin({ left: '16vp', right: '16vp', top: '12vp', bottom: '16vp' })

      // ── 帖子标题 ──
      if (!this.isUserDeleted) {
      Row() {
        Text('TA的探店笔记')
          .fontSize('17fp')
          .fontWeight(600)
          .fontColor('#182431')
        Blank()
        Text(`${this.posts.length}篇`)
          .fontSize('13fp')
          .fontColor('#999')
      }
      .width('100%')
      .padding({ left: '16vp', right: '16vp' })
      .margin({ bottom: '8vp' })
      }

      // ── 帖子列表（仅查看，无编辑/删除） ──
      if (this.isUserDeleted) {
        Column() {
          Text('该账号已注销')
            .fontSize('15fp')
            .fontColor('#BBB')
          Text('该用户数据已保留，但不可再登录使用')
            .fontSize('12fp')
            .fontColor('#CCC')
            .margin({ top: '6vp' })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else if (this.posts.length === 0) {
        Column() {
          Image($r('app.media.record'))
            .width('100vp')
            .height('100vp')
            .opacity(0.4)
          Text('TA还没有发布探店笔记')
            .fontSize('14fp')
            .fontColor('#999')
            .margin({ top: '8vp' })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Refresh({ refreshing: $$this.isRefreshing }) {
          List({ space: '10vp' }) {
            ForEach(this.posts, (post: FoodPostClass) => {
              ListItem() {
                this.PostCard(post)
              }
            }, (post: FoodPostClass) => post.id)
          }
          .scrollBar(BarState.Off)
          .padding({ left: '16vp', right: '16vp' })
        }
        .onRefreshing(() => {
          this.handleRefresh();
        })
        .layoutWeight(1)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF9F2')
  }

  @Builder
  PostCard(post: FoodPostClass) {
    Row() {
      Image(post.imageSrc)
        .width('80vp')
        .height('60vp')
        .objectFit(ImageFit.Cover)
        .borderRadius('8vp')

      Column() {
        Text(post.title)
          .fontSize('14fp')
          .fontWeight(FontWeight.Medium)
          .fontColor('#182431')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .margin({ bottom: '4vp' })

        Row() {
          Text(post.locationAddress
            ? post.location + ' · ' + post.locationAddress
            : post.location)
            .fontSize('11fp')
            .fontColor('#999')
        }
        .width('100%')

        Row() {
          Blank()
          Text(this.formatTime(post.timestamp))
            .fontSize('11fp')
            .fontColor('#999')
        }
        .width('100%')
      }
      .layoutWeight(1)
      .height('60vp')
      .margin({ left: '12vp' })
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.Center)
    }
    .width('100%')
    .padding('10vp')
    .backgroundColor(Color.White)
    .borderRadius('12vp')
    .onClick(() => {
      router.pushUrl({
        url: 'pages/PostDetailPage',
        params: { postId: post.id }
      });
    })
  }

  formatTime(timestamp: number): string {
    const diff = Date.now() - timestamp;
    if (diff < 60 * 1000) return '刚刚';
    if (diff < 60 * 60 * 1000) return Math.floor(diff / (60 * 1000)) + '分钟前';
    if (diff < 24 * 60 * 60 * 1000) return Math.floor(diff / (60 * 60 * 1000)) + '小时前';
    if (diff < 7 * 24 * 60 * 60 * 1000) return Math.floor(diff / (24 * 60 * 60 * 1000)) + '天前';
    const date = new Date(timestamp);
    return `${date.getMonth() + 1}月${date.getDate()}日`;
  }
}
