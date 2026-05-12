import { router } from '@kit.ArkUI';
import { promptAction } from '@kit.ArkUI';
import DataService from '../services/DataService';

@Entry
@Component
struct RegisterPage {
  @State userName: string = '';
  @State password: string = '';
  @State confirmPassword: string = '';
  @State cardOpacity: number = 0;
  @State cardTranslateY: number = 60;

  aboutToAppear(): void {
    setTimeout(() => {
      animateTo({
        duration: 600,
        curve: Curve.EaseOut
      }, () => {
        this.cardOpacity = 1;
        this.cardTranslateY = 0;
      });
    }, 300);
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
        // 返回按钮
        Row() {
          Image($r('app.media.left'))
            .width('24vp')
            .height('24vp')
            .fillColor(Color.White)
            .onClick(() => {
              router.back();
            })
          Blank()
        }
        .width('100%')
        .padding({ left: '8vp', top: '16vp' })
        .margin({ bottom: '28vp' })

        // 品牌区
        Column() {
          Text('加入我们')
            .fontSize('28fp')
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)
            .margin({ bottom: '6vp' })

          Text('开启你的校园美食探店之旅')
            .fontSize('14fp')
            .fontColor('#FFDDAA')
        }
        .alignItems(HorizontalAlign.Center)
        .margin({ bottom: '36vp' })

        // 注册卡片
        Column() {
          Text('创建账号')
            .fontSize('22fp')
            .fontWeight(FontWeight.Bold)
            .fontColor('#1A1A1A')
            .width('100%')
            .margin({ bottom: '4vp' })

          Text('注册新账号以发布和分享美食')
            .fontSize('14fp')
            .fontColor('#999999')
            .width('100%')
            .margin({ bottom: '24vp' })

          TextInput({ placeholder: '请输入用户名' })
            .maxLength(20)
            .type(InputType.Normal)
            .onChange((value: string) => { this.userName = value; })
            .inputStyle()

          TextInput({ placeholder: '请输入密码（6-16位）' })
            .maxLength(16)
            .type(InputType.Password)
            .onChange((value: string) => { this.password = value; })
            .inputStyle()

          TextInput({ placeholder: '请再次输入密码' })
            .maxLength(16)
            .type(InputType.Password)
            .onChange((value: string) => { this.confirmPassword = value; })
            .inputStyle()

          Button('注册')
            .width('100%')
            .height('48vp')
            .fontSize('17fp')
            .fontWeight(FontWeight.Medium)
            .backgroundColor('#FF7B42')
            .borderRadius('10vp')
            .margin({ top: '8vp', bottom: '24vp' })
            .onClick(() => { this.handleRegister(); })

          Row() {
            Text('已有账号？')
              .fontSize('14fp')
              .fontColor('#999999')
            Text('立即登录')
              .fontSize('14fp')
              .fontColor('#FF7B42')
              .fontWeight(FontWeight.Medium)
              .margin({ left: '4vp' })
          }
          .onClick(() => {
            router.back();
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
    }
    .width('100%')
    .height('100%')
  }

  async handleRegister(): Promise<void> {
    if (this.userName.trim() === '') {
      promptAction.showToast({ message: '请输入用户名', duration: 2000 });
      return;
    }
    if (this.password.length < 6) {
      promptAction.showToast({ message: '密码至少6位', duration: 2000 });
      return;
    }
    if (this.password !== this.confirmPassword) {
      promptAction.showToast({ message: '两次密码不一致', duration: 2000 });
      return;
    }

    let user = await DataService.register(this.userName.trim(), this.password);
    if (user) {
      promptAction.showToast({ message: '注册成功', duration: 2000 });
      router.back();
    } else {
      promptAction.showToast({ message: '用户名已存在', duration: 2000 });
    }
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
