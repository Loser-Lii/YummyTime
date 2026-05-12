import { router, promptAction } from '@kit.ArkUI';
import { FoodPostClass, UserClass } from '../model/FoodPostModel';
import DataService from '../services/DataService';

@Component
export default struct MinePage {
  // ── 他人主页模式 ──
  @StorageProp('targetUserId') targetUserId: string = '';
  @State targetUser: UserClass | null = null;
  @State isFollowing: boolean = false;
  @State isFollowedBy: boolean = false;
  @State isFollowBtnLoading: boolean = false;

  // ── 自身数据 ──
  @StorageLink('profileVersion') @Watch('refreshUserProfile') profileVersion: number = 0;
  @StorageLink('statsVersion') @Watch('refreshUserProfile') statsVersion: number = 0;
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
  @State myPosts: FoodPostClass[] = [];
  @State refreshFlag: number = 0;
  @State isRefreshing: boolean = false;
  @State showSettingsSheet: boolean = false;
  @State showAccountSheet: boolean = false;
  @State localAccounts: UserClass[] = [];
  @State isLoadingAccounts: boolean = false;

  // ── 模式判断 ──
  get isViewingOther(): boolean {
    return this.targetUserId !== '' &&
      DataService.isLoggedIn() &&
      this.targetUserId !== DataService.currentUser!.id;
  }

  // ── 关注按钮 ──
  get followButtonText(): string {
    if (this.isFollowing && this.isFollowedBy) return '互相关注';
    if (this.isFollowedBy) return '回关';
    if (this.isFollowing) return '已关注';
    return '关注';
  }
  get followButtonActive(): boolean {
    return !this.isFollowing;
  }

  aboutToAppear(): void {
    // @StorageProp 为主；若为空则用路由参数兜底
    if (this.targetUserId === '') {
      const params = router.getParams() as Record<string, Object>;
      if (params && params['userId']) {
        this.targetUserId = params['userId'] as string;
      }
    }
    if (this.targetUserId !== '') {
      this.loadOtherUserData();
    } else {
      this.refreshUserProfileAndPosts();
    }
  }

  onPageShow(): void {
    if (this.isViewingOther) {
      this.loadOtherUserData();
    } else {
      this.refreshUserProfile();
      this.handlePendingPost();
    }
  }

  // ═══════ 加载他人数据 ═══════
  async loadOtherUserData(): Promise<void> {
    this.isRefreshing = true;
    try {
      this.targetUser = await DataService.getUserById(this.targetUserId);
      if (this.targetUser) {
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
        this.myPosts = await DataService.getPostsByUser(this.targetUserId);

        // 关注状态
        this.isFollowing = await DataService.isFollowing(this.targetUserId);
        this.isFollowedBy = await DataService.isFollowedBy(this.targetUserId);
      } else {
        this.hasUser = false;
      }
    } catch (e) {
      console.error('[MinePage] loadOtherUserData failed', JSON.stringify(e));
      this.hasUser = false;
    }
    this.isRefreshing = false;
  }

  // ═══════ 自身数据刷新 ═══════
  async refreshUserProfileAndPosts(): Promise<void> {
    const u = DataService.currentUser;
    if (!u) {
      this.hasUser = false;
      this.userNickname = '';
      this.userGender = '';
      this.userDepartment = '';
      this.userBio = '';
      this.userTastes = [];
      this.userAvatar = '';
      this.userPostCount = 0;
      this.userLikedCount = 0;
      this.userFanCount = 0;
      this.userFollowCount = 0;
      this.myPosts = [];
      this.refreshFlag++;
      return;
    }

    try {
      await DataService.refreshCurrentUserStats();
    } catch (e) {
      console.error('[MinePage] refreshCurrentUserStats failed', JSON.stringify(e));
    }

    try {
      this.myPosts = await DataService.getMyPosts();
    } catch (e) {
      console.error('[MinePage] getMyPosts failed', JSON.stringify(e));
      this.myPosts = [];
    }

    const user = DataService.currentUser;
    if (user) {
      this.hasUser = true;
      this.userNickname = user.displayName();
      this.userGender = user.gender;
      this.userDepartment = user.department;
      this.userBio = user.bio;
      this.userTastes = [...user.tastePreferences];
      this.userAvatar = user.avatar;
      this.userPostCount = user.postCount ?? 0;
      this.userLikedCount = user.likedCount ?? 0;
      this.userFanCount = user.fanCount ?? 0;
      this.userFollowCount = user.followCount ?? 0;
    } else {
      this.hasUser = false;
      this.userNickname = '';
      this.userGender = '';
      this.userDepartment = '';
      this.userBio = '';
      this.userTastes = [];
      this.userAvatar = '';
      this.userPostCount = 0;
      this.userLikedCount = 0;
      this.userFanCount = 0;
      this.userFollowCount = 0;
    }
    this.refreshFlag++;
  }

  refreshUserProfile(): void {
    this.refreshUserProfileAndPosts();
  }

  async handleRefresh(): Promise<void> {
    this.isRefreshing = true;
    try {
      if (this.isViewingOther) {
        await this.loadOtherUserData();
      } else {
        await this.refreshUserProfileAndPosts();
      }
    } finally {
      this.isRefreshing = false;
    }
  }

  handlePendingPost(): void {
    const newPost: FoodPostClass | null = DataService.consumePendingNewPost();
    if (newPost) {
      this.myPosts = [newPost, ...this.myPosts];
      this.userPostCount = DataService.currentUser?.postCount ?? this.myPosts.length;
      return;
    }
    const updatedPost: FoodPostClass | null = DataService.consumePendingUpdatedPost();
    if (updatedPost) {
      this.myPosts = this.myPosts.map((p: FoodPostClass) => p.id === updatedPost.id ? updatedPost : p);
      return;
    }
  }

  getGenderIcon(): string {
    if (this.userGender === 'male') return '♂';
    if (this.userGender === 'female') return '♀';
    return '';
  }

  // ── 关注/取关 ──
  async toggleFollow(): Promise<void> {
    if (this.targetUserId === '') {
      return;
    }
    this.isFollowBtnLoading = true;
    try {
      if (this.isFollowing) {
        await DataService.unfollowUser(this.targetUserId);
        this.isFollowing = false;
        promptAction.showToast({ message: '已取消关注', duration: 1500 });
      } else {
        await DataService.followUser(this.targetUserId);
        this.isFollowing = true;
        this.isFollowedBy = await DataService.isFollowedBy(this.targetUserId);
        promptAction.showToast({ message: this.isFollowedBy ? '互相关注' : '已关注', duration: 1500 });
      }
      // 刷新目标用户数据
      const u = await DataService.getUserById(this.targetUserId);
      if (u) {
        this.targetUser = u;
        this.userFanCount = u.fanCount ?? 0;
        this.userFollowCount = u.followCount ?? 0;
      }
    } finally {
      this.isFollowBtnLoading = false;
    }
  }

  // ── 跳转私信 ──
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
    Stack() {
      Column() {
        // ── 他人模式顶栏 ──
      if (this.isViewingOther) {
        Row() {
          Image($r('app.media.left'))
            .width('24vp')
            .height('24vp')
            .margin({ left: '16vp' })
            .onClick(() => router.back())
          Text(this.targetUser?.displayName() ?? '用户主页')
            .fontSize('17fp')
            .fontWeight(FontWeight.Medium)
            .fontColor('#1A1A1A')
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
            .margin({ right: '40vp' })
        }
        .width('100%')
        .height('50vp')
        .backgroundColor(Color.White)
        .border({ width: { bottom: '0.5vp' }, color: '#F5F5F5' })
      }

      // ── 用户信息卡片 ──
      Column() {
        // 顶部：头像 + 昵称/院系/签名/标签 + 操作按钮
        Row() {
          // 头像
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
          .onClick(() => {
            if (!this.isViewingOther) {
              router.pushUrl({ url: 'pages/ProfileEditPage' });
            }
          })

          // 昵称 + 性别标签
          Column() {
            Row({ space: '6vp' }) {
              Text(this.hasUser ? this.userNickname : '未登录')
                .fontSize('18fp')
                .fontWeight(600)
                .fontColor('#182431')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })

              if (this.hasUser && this.userGender) {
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
                    .fontColor('#FF7B42')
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

          // 操作按钮：他人 → 私信+关注 | 自己 → 编辑资料
          if (this.isViewingOther) {
            Row({ space: '8vp' }) {
              Button('私信')
                .height('28vp')
                .fontSize('12fp')
                .fontWeight(FontWeight.Medium)
                .fontColor('#FF7B42')
                .backgroundColor(Color.Transparent)
                .border({ width: '1vp', color: '#FF7B42', radius: '14vp' })
                .padding({ left: '14vp', right: '14vp' })
                .onClick(() => this.goChat())

              Button(this.followButtonText)
                .height('28vp')
                .fontSize('12fp')
                .fontWeight(FontWeight.Medium)
                .fontColor(this.followButtonActive ? '#FF7B42' : '#8C8C8C')
                .backgroundColor(this.followButtonActive ? Color.Transparent : '#F5F5F5')
                .border({
                  width: '1vp',
                  color: this.followButtonActive ? '#FF7B42' : '#F5F5F5',
                  radius: '14vp'
                })
                .padding({ left: '14vp', right: '14vp' })
                .enabled(!this.isFollowBtnLoading)
                .onClick(() => this.toggleFollow())
            }
          } else if (this.hasUser) {
            Row({ space: '8vp' }) {
              Text('编辑资料')
                .fontSize('11fp')
                .fontColor('#FF7B42')
                .padding({ left: '12vp', right: '12vp', top: '4vp', bottom: '4vp' })
                .border({ width: '1vp', color: '#FF7B42', radius: '10vp' })
                .onClick(() => {
                  router.pushUrl({ url: 'pages/ProfileEditPage' });
                })
              Image($r('app.media.setting'))
                .width('20vp')
                .height('20vp')
                .onClick(() => {
                  this.showSettingsSheet = true;
                })
            }
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)

        // 个性签名
        if (this.hasUser && this.userBio) {
          Text(this.userBio)
            .fontSize('14fp')
            .fontColor('#555')
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .margin({ top: '10vp' })
        }

        // 分割线
        Divider()
          .color('#F0F0F0')
          .width('100%')
          .margin({ top: '12vp', bottom: '10vp' })

        // 统计数据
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
          .onClick(() => {
            if (!this.isViewingOther) {
              router.pushUrl({ url: 'pages/FanListPage' });
            }
          })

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
          .onClick(() => {
            if (!this.isViewingOther) {
              router.pushUrl({ url: 'pages/FollowListPage' });
            }
          })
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
      Row() {
        Text(this.isViewingOther ? 'TA的探店笔记' : '我的探店笔记')
          .fontSize('17fp')
          .fontWeight(600)
          .fontColor('#182431')
        Blank()
        Text(`${this.myPosts.length}篇`)
          .fontSize('13fp')
          .fontColor('#999')
      }
      .width('100%')
      .padding({ left: '16vp', right: '16vp' })
      .margin({ bottom: '8vp' })

      // ── 帖子列表 ──
      if (this.myPosts.length === 0) {
        Column() {
          Image($r('app.media.record'))
            .width('100vp')
            .height('100vp')
            .opacity(0.4)
          if (this.isViewingOther) {
            Text('TA还没有发布探店笔记')
              .fontSize('14fp')
              .fontColor('#999')
              .margin({ top: '8vp' })
          } else {
            Text('还没有发布探店笔记')
              .fontSize('14fp')
              .fontColor('#999')
              .margin({ top: '8vp' })
            Text('点击"发布"Tab开始分享美食吧！')
              .fontSize('12fp')
              .fontColor('#BBB')
              .margin({ top: '4vp' })
          }
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        Refresh({ refreshing: $$this.isRefreshing }) {
          List({ space: '10vp' }) {
            ForEach(this.myPosts, (post: FoodPostClass, index: number) => {
              ListItem() {
                this.PostCard(post, index)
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

      // ── 退出登录（仅自己模式） ──
      if (!this.isViewingOther && this.hasUser) {
        Button('退出登录')
          .width('90%')
          .height('42vp')
          .fontSize('15fp')
          .fontColor('#FF3B30')
          .backgroundColor('#FFF0F0')
          .borderRadius('10vp')
          .margin({ bottom: '20vp' })
          .onClick(() => {
            DataService.logout();
            promptAction.showToast({ message: '已退出登录', duration: 2000 });
            router.replaceUrl({ url: 'pages/LoginPage', params: { logout: true } });
          })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFF9F2')

    // ── 设置侧滑面板 ──
    if (this.showSettingsSheet) {
      Column() {
        // 半透明遮罩
      }
      .width('100%')
      .height('100%')
      .backgroundColor('rgba(0,0,0,0.4)')
      .onClick(() => {
        this.showSettingsSheet = false;
      })

      Column() {
        // 面板标题
        Text('设置')
          .fontSize('18fp')
          .fontWeight(600)
          .fontColor('#1A1A1A')
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: '20vp', bottom: '16vp' })

        Divider().color('#F0F0F0').width('100%')

        // 注销账号
        Row() {
          Text('注销账号')
            .fontSize('15fp')
            .fontColor('#1A1A1A')
        }
        .width('100%')
        .padding({ left: '20vp', right: '20vp', top: '16vp', bottom: '16vp' })
        .onClick(() => {
          this.showSettingsSheet = false;
          AlertDialog.show({
            title: '注销账号',
            message: '注销后该账号将无法登录使用，但您的点赞和评论数据会被保留。确认注销？',
            primaryButton: { value: '取消', fontColor: '#8C8C8C', action: () => {} },
            secondaryButton: {
              value: '确认注销', fontColor: '#FF3B30',
              action: async () => {
                await DataService.deleteAccount();
                promptAction.showToast({ message: '账号已注销', duration: 2000 });
                router.replaceUrl({ url: 'pages/LoginPage', params: { logout: true } });
              }
            }
          });
        })

        Divider().color('#F0F0F0').width('90%').margin({ left: '20vp' })

        // 切换账号
        Row() {
          Text('切换账号')
            .fontSize('15fp')
            .fontColor('#1A1A1A')
        }
        .width('100%')
        .padding({ left: '20vp', right: '20vp', top: '16vp', bottom: '16vp' })
        .onClick(async () => {
          this.isLoadingAccounts = true;
          try {
            this.localAccounts = await DataService.getLocalAccounts();
          } catch (_) {
            this.localAccounts = [];
          }
          this.isLoadingAccounts = false;
          this.showAccountSheet = true;
        })

        Divider().color('#F0F0F0').width('90%').margin({ left: '20vp' })

        // 退出登录
        Row() {
          Text('退出登录')
            .fontSize('15fp')
            .fontColor('#FF3B30')
        }
        .width('100%')
        .padding({ left: '20vp', right: '20vp', top: '16vp', bottom: '16vp' })
        .onClick(() => {
          this.showSettingsSheet = false;
          DataService.logout();
          promptAction.showToast({ message: '已退出登录', duration: 2000 });
          router.replaceUrl({ url: 'pages/LoginPage', params: { logout: true } });
        })

        Blank()
      }
      .width('65%')
      .height('100%')
      .backgroundColor(Color.White)
      .position({ right: 0, top: 0 })
      .transition(
        TransitionEffect.asymmetric(
          TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut })
            .combine(TransitionEffect.translate({ x: '100%' }).animation({ duration: 250, curve: Curve.EaseOut })),
          TransitionEffect.OPACITY.animation({ duration: 150, curve: Curve.EaseIn })
            .combine(TransitionEffect.translate({ x: '100%' }).animation({ duration: 200, curve: Curve.EaseIn }))
        )
      )
    }

    // ── 切换账号面板 ──
    if (this.showAccountSheet) {
      Column() {
        // 半透明遮罩
      }
      .width('100%')
      .height('100%')
      .backgroundColor('rgba(0,0,0,0.4)')
      .onClick(() => {
        this.showAccountSheet = false;
      })

      Column() {
        Text('切换账号')
          .fontSize('18fp')
          .fontWeight(600)
          .fontColor('#1A1A1A')
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: '20vp', bottom: '16vp' })

        Divider().color('#F0F0F0').width('100%')

        if (this.localAccounts.length === 0) {
          Column() {
            Text('暂无其他本地账号')
              .fontSize('14fp')
              .fontColor('#999')
              .margin({ top: '40vp' })
          }
          .width('100%')
        } else {
          List() {
            ForEach(this.localAccounts, (account: UserClass) => {
              ListItem() {
                Row() {
                  Image(account.avatar || $r('app.media.default_avatar'))
                    .width('40vp')
                    .height('40vp')
                    .borderRadius('20vp')
                    .objectFit(ImageFit.Cover)

                  Column() {
                    Text(account.displayName())
                      .fontSize('15fp')
                      .fontColor('#1A1A1A')
                      .fontWeight(FontWeight.Medium)
                    Text(account.userName)
                      .fontSize('12fp')
                      .fontColor('#999')
                      .margin({ top: '2vp' })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .margin({ left: '12vp' })
                  .layoutWeight(1)

                  Text('切换')
                    .fontSize('12fp')
                    .fontColor('#FF7B42')
                    .padding({ left: '12vp', right: '12vp', top: '4vp', bottom: '4vp' })
                    .border({ width: '1vp', color: '#FF7B42', radius: '10vp' })
                }
                .width('100%')
                .padding({ left: '20vp', right: '20vp', top: '12vp', bottom: '12vp' })
                .onClick(async () => {
                  this.showAccountSheet = false;
                  const user = await DataService.switchToAccount(account.id);
                  if (user) {
                    promptAction.showToast({ message: '已切换至 ' + user.displayName(), duration: 2000 });
                    this.refreshUserProfileAndPosts();
                  } else {
                    promptAction.showToast({ message: '切换失败，该账号可能已注销', duration: 2000 });
                  }
                })
              }
            }, (account: UserClass) => account.id)
          }
          .scrollBar(BarState.Off)
          .layoutWeight(1)
        }
      }
      .width('65%')
      .height('100%')
      .backgroundColor(Color.White)
      .position({ right: 0, top: 0 })
      .transition(
        TransitionEffect.asymmetric(
          TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut })
            .combine(TransitionEffect.translate({ x: '100%' }).animation({ duration: 250, curve: Curve.EaseOut })),
          TransitionEffect.OPACITY.animation({ duration: 150, curve: Curve.EaseIn })
            .combine(TransitionEffect.translate({ x: '100%' }).animation({ duration: 200, curve: Curve.EaseIn }))
        )
      )
    }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  PostCard(post: FoodPostClass, index: number) {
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
          Text(post.locationAddress ? post.location + ' · ' + post.locationAddress : post.location)
            .fontSize('11fp')
            .fontColor('#999')
        }
        .width('100%')
        .margin({ bottom: '4vp' })

        // 编辑/删除 + 时间（仅自己模式）
        if (!this.isViewingOther) {
          Row() {
            Row({ space: '12vp' }) {
              Text('编辑')
                .fontSize('12fp')
                .fontColor('#007DFF')
                .onClick(() => {
                  router.pushUrl({
                    url: 'pages/CreateEditPostPage',
                    params: { postId: post.id }
                  });
                })
              Text('删除')
                .fontSize('12fp')
                .fontColor('#FF3B30')
                .onClick(() => {
                  AlertDialog.show({
                    title: '确认删除该笔记？',
                    message: '删除后将不可恢复',
                    primaryButton: { value: '取消', fontColor: '#8C8C8C', action: () => {} },
                    secondaryButton: { value: '确认删除', fontColor: '#FF3B30',
                      action: async () => {
                        DataService.deletePost(post.id);
                        await this.refreshUserProfileAndPosts();
                        promptAction.showToast({ message: '已删除', duration: 1500 });
                      }
                    }
                  });
                })
            }
            Blank()
            Text(this.formatTime(post.timestamp))
              .fontSize('11fp')
              .fontColor('#999')
          }
          .width('100%')
        } else {
          Row() {
            Blank()
            Text(this.formatTime(post.timestamp))
              .fontSize('11fp')
              .fontColor('#999')
          }
          .width('100%')
        }
      }
      .layoutWeight(1)
      .height('60vp')
      .margin({ left: '12vp' })
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.SpaceBetween)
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
    let diff = Date.now() - timestamp;
    if (diff < 60 * 1000) return '刚刚';
    if (diff < 60 * 60 * 1000) return Math.floor(diff / (60 * 1000)) + '分钟前';
    if (diff < 24 * 60 * 60 * 1000) return Math.floor(diff / (60 * 60 * 1000)) + '小时前';
    if (diff < 7 * 24 * 60 * 60 * 1000) return Math.floor(diff / (24 * 60 * 60 * 1000)) + '天前';
    let date = new Date(timestamp);
    return `${date.getMonth() + 1}月${date.getDate()}日`;
  }
}
