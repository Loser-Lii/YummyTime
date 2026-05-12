import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import DataService from '../services/DataService';

@Entry
@Component
struct LoginPage {
  @State account: string = '';
  @State password: string = '';
  @State rememberPassword: boolean = false;
  @State autoLogin: boolean = false;
  // 动画状态
  @State cardOpacity: number = 0;
  @State cardTranslateY: number = 60;
  @State isLoading: boolean = false;
  // 首次登录弹窗
  @State showProfileDialog: boolean = false;
  // 是否已完成初始加载
  private prefsLoaded: boolean = false;

  aboutToAppear(): void {
    this.loadSavedCredentials();
  }

  async loadSavedCredentials(): Promise<void> {
    try {
      // 检测是否从主动退出跳转过来（仅跳过本次自动登录，不清除任何偏好设置）
      const params = router.getParams() as Record<string, Object>;
      const justLoggedOut: boolean = params && params['logout'] === true;
      if (justLoggedOut) {
        router.clear();
      }

      const prefs = await preferences.getPreferences(getContext(this), 'login_prefs');
      this.account = await prefs.get('account', '') as string;
      this.rememberPassword = await prefs.get('rememberPassword', false) as boolean;
      this.autoLogin = await prefs.get('autoLogin', false) as boolean;
      // 自动登录联动：勾选自动登录时也视为记住密码
      if (this.rememberPassword || this.autoLogin) {
        this.password = await prefs.get('password', '') as string;
      }
      this.prefsLoaded = true;

      if (this.autoLogin && !justLoggedOut && this.account.trim() !== '' && this.password.trim() !== '') {
        // 自动登录：显示加载状态，跳过卡片动画
        this.isLoading = true;
        await this.performLogin();
      } else {
        // 正常展示卡片滑入动画
        this.animateCardIn();
      }
    } catch (_) {
      this.prefsLoaded = true;
      this.animateCardIn();
    }
  }

  animateCardIn(): void {
    setTimeout(() => {
      animateTo({
        duration: 600,
        curve: Curve.EaseOut
      }, () => {
        this.cardOpacity = 1;
        this.cardTranslateY = 0;
      });
    }, 500);
  }

  async saveCredentials(): Promise<void> {
    try {
      const prefs = await preferences.getPreferences(getContext(this), 'login_prefs');
      await prefs.put('account', this.account.trim());
      if (this.rememberPassword || this.autoLogin) {
        await prefs.put('password', this.password);
      } else {
        await prefs.put('password', '');
      }
      await prefs.put('rememberPassword', this.rememberPassword);
      await prefs.put('autoLogin', this.autoLogin);
      await prefs.flush();
    } catch (_) {
      // 存储失败不影响登录流程
    }
  }

  async performLogin(): Promise<void> {
    // 确保加载动画最少显示 800ms，避免一闪而过
    const MIN_LOADING_MS = 800;
    const startTime = Date.now();

    const user = await DataService.login(this.account.trim(), this.password);

    // 如果登录太快，补足到最低时长
    const elapsed = Date.now() - startTime;
    if (elapsed < MIN_LOADING_MS) {
      await new Promise<void>(r => setTimeout(r, MIN_LOADING_MS - elapsed));
    }

    if (user) {
      await this.saveCredentials();
      this.isLoading = false;
      if (user.isFirstLogin) {
        this.showProfileDialog = true;
        this.cardOpacity = 1;
        this.cardTranslateY = 0;
        return;
      }
      promptAction.showToast({ message: '登录成功', duration: 2000 });
      router.replaceUrl({ url: 'pages/MainPage' });
    } else {
      this.isLoading = false;
      // 自动登录失败则展示卡片让用户手动输入
      if (this.autoLogin) {
        this.animateCardIn();
        promptAction.showToast({
          message: '自动登录失败，请手动登录',
          duration: 2000
        });
      }
    }
  }

  build() {
    Stack() {
      // ═══ 第 1 层：全屏美食背景 ═══
      Image($r('app.media.login_background'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      // ═══ 第 2 层：暗色蒙版 ═══
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#55000000')

      // ═══ 第 3 层：内容区 ═══
      Column() {
        // 品牌区
        Column() {
          Text('YummyTime')
            .fontSize('36fp')
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .margin({ bottom: '8vp' })

          Text('发现校园每一口美味')
            .fontSize('15fp')
            .fontColor('#FFDDAA')
            .letterSpacing('2fp')
        }
        .alignItems(HorizontalAlign.Center)
        .margin({ top: '100vp', bottom: '44vp' })

        // 登录卡片 —— 带动画
        Column() {
          Text('欢迎回来')
            .fontSize('22fp')
            .fontWeight(FontWeight.Bold)
            .fontColor('#1A1A1A')
            .width('100%')
            .margin({ bottom: '4vp' })

          Text('登录以继续你的美食之旅')
            .fontSize('14fp')
            .fontColor('#999999')
            .width('100%')
            .margin({ bottom: '28vp' })

          TextInput({ placeholder: '请输入用户名', text: this.account })
            .maxLength(20)
            .type(InputType.Normal)
            .onChange((value: string) => { this.account = value; })
            .inputStyle()

          TextInput({ placeholder: '请输入密码', text: this.password })
            .maxLength(16)
            .type(InputType.Password)
            .onChange((value: string) => { this.password = value; })
            .inputStyle()

          // 记住密码 / 自动登录
          Row() {
            Row() {
              Checkbox()
                .select(this.rememberPassword)
                .selectedColor('#FF7B42')
                .width('18vp')
                .height('18vp')
                .onChange((value: boolean) => {
                  this.rememberPassword = value;
                  if (!value) {
                    this.autoLogin = false;
                  }
                })
              Text('记住密码')
                .fontSize('13fp')
                .fontColor('#666')
                .margin({ left: '6vp' })
            }

            Blank()

            Row() {
              Checkbox()
                .select(this.autoLogin)
                .selectedColor('#FF7B42')
                .width('18vp')
                .height('18vp')
                .onChange((value: boolean) => {
                  this.autoLogin = value;
                  if (value) {
                    this.rememberPassword = true;
                  }
                })
              Text('自动登录')
                .fontSize('13fp')
                .fontColor('#666')
                .margin({ left: '6vp' })
            }
          }
          .width('100%')
          .margin({ bottom: '16vp' })

          Button('登录')
            .width('100%')
            .height('48vp')
            .fontSize('17fp')
            .fontWeight(FontWeight.Medium)
            .backgroundColor('#FF7B42')
            .borderRadius('10vp')
            .margin({ top: '8vp', bottom: '24vp' })
            .onClick(() => { this.handleLogin(); })

          Button('重置数据库')
            .width('100%')
            .height('40vp')
            .fontSize('13fp')
            .fontColor('#999999')
            .backgroundColor('#F5F5F5')
            .borderRadius('10vp')
            .margin({ top: '4vp' })
            .onClick(() => { this.resetDatabase(); })

          Row() {
            Text('还没有账号？')
              .fontSize('14fp')
              .fontColor('#999999')
            Text('立即注册')
              .fontSize('14fp')
              .fontColor('#FF7B42')
              .fontWeight(FontWeight.Medium)
              .margin({ left: '4vp' })
          }
          .onClick(() => {
            router.pushUrl({ url: 'pages/RegisterPage' });
          })
        }
        .width('100%')
        .backgroundColor('#FFFFFF')
        .borderRadius('16vp')
        .padding({ left: '26vp', right: '26vp', top: '30vp', bottom: '30vp' })
        .opacity(this.cardOpacity)
        .translate({ y: this.cardTranslateY })
      }
      .width('100%')
      .height('100%')
      .padding({ left: '22vp', right: '22vp' })

      // ═══ 第 4 层：登录加载动画 ═══
      if (this.isLoading) {
        Column() {
          Column() {
            // 旋转加载圈圈
            LoadingProgress()
              .width('40vp')
              .height('40vp')
              .color(Color.White)

            Text('正在登录…')
              .fontSize('14fp')
              .fontColor(Color.White)
              .margin({ top: '12vp' })
          }
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#88000000')
        .justifyContent(FlexAlign.Center)
      }

      // ═══ 第 5 层：首次登录提示弹窗 ═══
      if (this.showProfileDialog) {
        this.ProfilePromptDialog()
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  ProfilePromptDialog() {
    Column() {
      Column() {
        Text('🎉')
          .fontSize('44fp')
          .margin({ bottom: '12vp' })

        Text('欢迎加入 YummyTime！')
          .fontSize('20fp')
          .fontWeight(FontWeight.Bold)
          .fontColor('#1A1A1A')
          .margin({ bottom: '6vp' })

        Text('检测到你是第一次登录，建议先完善个人资料，\n让更多吃货小伙伴认识你！')
          .fontSize('14fp')
          .fontColor('#666')
          .textAlign(TextAlign.Center)
          .lineHeight('20fp')
          .margin({ bottom: '24vp' })

        Button('立即完善资料')
          .width('100%')
          .height('44vp')
          .fontSize('16fp')
          .fontWeight(FontWeight.Medium)
          .backgroundColor('#FF7B42')
          .borderRadius('10vp')
          .onClick(() => {
            DataService.markFirstLoginDone();
            this.showProfileDialog = false;
            router.replaceUrl({ url: 'pages/MainPage' });
            setTimeout(() => {
              router.pushUrl({ url: 'pages/ProfileEditPage' });
            }, 300);
          })

        Button('以后再说')
          .width('100%')
          .height('44vp')
          .fontSize('14fp')
          .fontColor('#999')
          .backgroundColor(Color.Transparent)
          .margin({ top: '8vp' })
          .onClick(() => {
            DataService.markFirstLoginDone();
            this.showProfileDialog = false;
            router.replaceUrl({ url: 'pages/MainPage' });
          })
      }
      .width('80%')
      .backgroundColor(Color.White)
      .borderRadius('16vp')
      .padding({ left: '24vp', right: '24vp', top: '28vp', bottom: '24vp' })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#88000000')
    .justifyContent(FlexAlign.Center)
  }

  async handleLogin(): Promise<void> {
    if (this.account.trim() === '') {
      promptAction.showToast({ message: '请输入账号', duration: 2000 });
      return;
    }
    if (this.password.trim() === '') {
      promptAction.showToast({ message: '请输入密码', duration: 2000 });
      return;
    }

    this.isLoading = true;
    await this.performLogin();
  }

  async resetDatabase(): Promise<void> {
    await DataService.resetDatabase();
    promptAction.showToast({ message: '数据库已重置', duration: 1500 });
  }
}

@Extend(TextInput)
function inputStyle() {
  .height('48vp')
  .fontSize('15fp')
  .placeholderColor('#C0C0C0')
  .backgroundColor('#F8F8F8')
  .borderRadius('10vp')
  .width('100%')
  .padding({ left: '14vp' })
  .margin({ bottom: '14vp' })
}
