<div align="center">

<img src="release/branding/icon-play-512.png" alt="safeKor 앱 아이콘" width="120">

# safeKor

주변 대피소 확인부터 오프라인 행동요령, 가족 만남 계획까지. 평소에 준비하세요.

<a href="https://play.google.com/store/apps/details?id=kr.safekor.app"><img src="https://play.google.com/intl/en_us/badges/static/images/badges/ko_badge_web_generic.png" alt="Google Play에서 다운로드" height="80"></a>

iPhone에서는 [웹앱(PWA)](https://safe-korea-shelter-api.trovapp.workers.dev/intro/)으로 사용할 수 있습니다.

</div>

<p align="center">
  <img src="release/branding/feature-graphic-1024x500.png" alt="safeKor 피처 그래픽">
</p>

<table align="center">
  <tr>
    <td><img src="release/store/ko-KR/upload-screenshots/01-home-current.png" alt="홈 화면" width="200"></td>
    <td><img src="release/store/ko-KR/upload-screenshots/02-offline-map-current.png" alt="저장한 오프라인 지도" width="200"></td>
    <td><img src="release/store/ko-KR/upload-screenshots/03-shelter-map-current.png" alt="대피소 지도" width="200"></td>
    <td><img src="release/store/ko-KR/upload-screenshots/04-actions-current.png" alt="상황별 행동요령" width="200"></td>
  </tr>
</table>

갑작스러운 상황에 무엇부터 해야 할지 막막할 때, 평소에 준비한 안내를 꺼내 보세요.
safeKor는 대피시설 확인과 비상시 이동 행동, 가족의 사전 약속을 돕는 비의료 대피 안내 도구입니다.

## 주요 기능

**어디로 대피할지 미리 확인**
시·도와 시·군·구를 선택해 정부 사이트에 등재된 민방위 대피시설을 조회합니다. 위치 권한을 허용하면 현재 위치에서의 직선거리와 함께 시설의 출처·조회 시각을 확인할 수 있습니다.

**내 상황에 맞는 행동요령**
공습·경계·화생방 등 상황과 실내·실외·이동 중 환경을 직접 골라 우선 행동을 확인합니다. 정부 원문을 요약한 안내이며 최신 재난문자·정부 방송·현장 지시를 우선합니다.

**인터넷 없이도 핵심 안내**
행동요령은 앱에 포함되어 있고, Android에 저장한 대피소 정보와 주변 지도, 가족 계획, 준비물 체크도 오프라인에서 볼 수 있습니다. 새 시설 조회·온라인 지도·로드뷰·온라인 라디오는 인터넷 연결이 필요합니다.

**가족과 먼저 정하는 만남 장소**
첫 번째·대체 만남 장소와 가족 약속을 기기에 보관하고, 내용을 확인한 뒤 원하는 메신저로 전달할 수 있습니다. 가족 위치를 추적하거나 메시지를 자동 발송하지 않습니다.

**평소에 연습하고 준비**
준비물 체크리스트와 훈련 표시가 있는 모의 화면으로 대피 행동을 익힙니다. 준비물을 찾느라 실제 대피를 지체하지 마세요.

## 이용 전 확인

- 의료 진단·치료·복약량 결정·응급처치 술기 안내를 제공하지 않습니다. 개인의 증상·건강 기록을 입력받거나 분석하지 않습니다.
- 정부·지자체 공식 앱이 아니며 공식 기관의 인증이나 제휴를 의미하지 않습니다.
- 모의 화면·테스트 알림은 훈련용입니다. 실제 상황에서는 재난문자·정부 방송·현장 지시를 직접 확인하세요. 자동 구조 요청이나 가족에게 문자 자동 발송은 하지 않습니다.
- 시설 등재와 가까운 거리가 현재 개방, 수용 가능 여부 또는 이동 경로의 안전을 보장하지 않습니다. 표시된 거리는 도보 경로나 도착 시간의 보장이 아닙니다.
- 회원가입 없이 사용할 수 있습니다. 위치와 알림은 선택 기능이며 위치를 거부해도 지역 직접 선택과 행동요령을 사용할 수 있습니다.
- 가족 계획·사진·준비물은 기기에 저장합니다. 지도·온라인 조회 시 외부 서비스가 처리하는 정보는 개인정보처리방침에서 확인하세요.

## 개인정보·문의·출처

- 개인정보처리방침: https://safe-korea-shelter-api.trovapp.workers.dev/privacy
- 문의 및 도움말: https://safe-korea-shelter-api.trovapp.workers.dev/support
- 공식 시설·행동요령 출처: 행정안전부 국민안전24 https://www.safekorea.go.kr

## 개발자용

Android 앱은 Flutter, 대피소 조회 API와 iPhone용 웹앱 호스팅은 Cloudflare Workers로 만들었습니다.
개발 과정과 검증 기록은 [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md), 출시 점검 항목은 [RELEASE_CHECKLIST.md](RELEASE_CHECKLIST.md)에 있습니다.

```sh
cd /Users/gimtaehyeong/orca/safe-korea
.tools/flutter/bin/flutter pub get
.tools/flutter/bin/flutter devices
./scripts/run_app.sh emulator-5556
```
