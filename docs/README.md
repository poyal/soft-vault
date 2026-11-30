# Soft Vault 문서 안내

Soft Vault의 구현·검증·배포 절차를 정리한다. 요구사항과 사용자 결정은 [계획서](../plan.md), 설치와 기본 사용법은 [루트 README](../README.md)를 기준으로 한다. 마지막 갱신일은 2026-12-01이다.

## 작업별 입구

| 하려는 일 | 문서 |
| --- | --- |
| 개발 환경 준비, 변경에 맞는 검사 선택 | [개발 가이드](development.md) |
| 화면·저장소·파일 작업의 책임 파악 | [구현 구조](architecture.md) |
| 후보 확정, Windows 패키징, 설치 검증, 게시 준비 | [릴리즈 가이드](release.md) |
| 기능·실패·복구 시나리오 확인 | [E2E 기준](e2e.md) |
| 디자인 대조, 창 가장자리 여백 확인 | [디자인 검수](design-review.md) |
| CPU·GPU·프레임·부하 측정 | [성능과 스트레스 검사](performance.md) |
| 앱 잠금, 원본 보존, 백업 범위 확인 | [사생활 보호와 데이터](privacy-and-data.md) |
| Mac·Windows 원격 환경과 HDR 검증 준비 | [원격 실기 검증](remote-testing.md) |
| 문서 갱신, 다른 프로젝트에서 채택한 원칙 확인 | [문서 운영과 참고 검토](documentation.md) |
| 새 후보 기록 만들기 | [검증 기록 템플릿](templates/verification.md), [사용자 릴리즈 노트 템플릿](templates/release-notes.md) |

## 현재 확인된 범위

- `0.3.7`은 Windows·Mac 재생 라이브러리를 교체하고 백업과 업데이트 복구를 보강했습니다. [변경 안내](releases/v0.3.7/README.md) · [검증 기록](releases/v0.3.7/VERIFICATION.md)

- `0.3.6`은 Mac에서 종료 요청이 겹칠 때 이어보기 저장과 재생기 해제를 완료하도록 수정했습니다. [변경 안내](releases/v0.3.6/README.md) · [설치·배포 검증](releases/v0.3.6/VERIFICATION.md)

- `0.3.5`는 재생 중 같은 지점을 다시 선택하는 동작과 연속 이동 중 종료할 때의 이어보기 위치 보존을 개선했다. [변경 안내](releases/v0.3.5/README.md) · [설치·배포 검증](releases/v0.3.5/VERIFICATION.md) · [플레이어·언어·OS별 비교 측정](verification/2026-11-23-playback-recovery.md)

- `0.3.4`는 반복 탐색·재생바 드래그 반응과 재생 중 백그라운드 작업을 개선했다. Windows·Mac 설치·30분 재생·업데이트 서명 검증 후 [정식 공개](https://github.com/poyal/soft-vault/releases/tag/v0.3.4)했으며, 공개 파일 8개의 재다운로드 크기·해시가 일치한다. [검증 기록](releases/v0.3.4/VERIFICATION.md), [변경 안내](releases/v0.3.4/README.md)에 구버전에서도 재현된 4K60 진단 화면의 렌더 드롭과 검증 제한을 기록한다.

- `0.3.3`은 HTTPS 배우 이미지 가져오기 오류를 수정했다. 중단된 동일 후보 검증을 재개해 양쪽 실제 HTTPS 회귀·설치·업데이트 서명 검증 후 [정식 공개](https://github.com/poyal/soft-vault/releases/tag/v0.3.3)했다. 공개 파일 8개의 크기·해시가 일치한다. [검증 기록](releases/v0.3.3/VERIFICATION.md), [변경 안내](releases/v0.3.3/README.md)를 참고한다.

- `0.3.2`는 목록·재생 컨트롤을 정리하고 평점 입력·필터 표시를 수정했다. 양쪽 네이티브 검사와 EXE·DMG 설치 검증, 업데이트 서명 검증 후 [정식 공개](https://github.com/poyal/soft-vault/releases/tag/v0.3.2)했다. 공개 파일 8개의 재다운로드 크기·해시가 일치한다. [검증 기록](releases/v0.3.2/VERIFICATION.md), [변경 안내](releases/v0.3.2/README.md), [화면 검수](releases/v0.3.2/SCREENSHOT-REVIEW.md)를 참고한다.

- `0.3.1`은 Windows·Mac 자동 검사·EXE/DMG 설치 검증과 화면 246장 검수 후 [정식 공개](https://github.com/poyal/soft-vault/releases/tag/v0.3.1)했다. 단축키 표시 크기와 빠른 재생 요청 순서 문제를 수정했고 공개 파일 8개의 재다운로드 해시가 일치한다. [검증 기록](releases/v0.3.1/VERIFICATION.md), [화면 검수](releases/v0.3.1/SCREENSHOT-REVIEW.md), [배포 안내](releases/v0.3.1/README.md)를 참고한다.

- `0.3.0+4`는 화면 개편·배우 이미지 가져오기를 포함하며 Windows·Mac 자동 검사와 EXE·DMG 설치 검증 후 [정식 공개](https://github.com/poyal/soft-vault/releases/tag/v0.3.0)했다. 공개 파일 8개의 재다운로드 크기·해시가 일치한다. 게시 근거와 제한은 [0.3.0 검증 기록](releases/v0.3.0/VERIFICATION.md), 변경 사항은 [배포 안내](releases/v0.3.0/README.md)를 참고한다.

- `0.2.1+3`은 Windows·Mac 자동 검사와 EXE·DMG 설치 검증 후 [정식 공개](https://github.com/poyal/soft-vault/releases/tag/v0.2.1)했다. Mac 크기 변경 중 발견한 Impeller 충돌은 Skia 설정으로 회피하고 네이티브 검사를 다시 통과했다. 기존 키로 양쪽 업데이트를 서명했고 공개 파일 8개의 재다운로드 해시가 일치한다. [0.2.1 검증 기록](releases/v0.2.1/VERIFICATION.md)을 참고한다.
- 폴더 등록에서 전체 영상 해시·썸네일 완료를 기다리던 문제의 Windows 로컬 수정과 Falcon 관리 메뉴 검토는 [2026-11-10 기록](verification/2026-11-10-folder-loading.md)에 있다. 공개 릴리즈 게시·Mac 실기 결과와 구분한다.
- `0.2.0+2`는 별도 Windows와 Mac의 필수 자동 검사·설치 검증 후 [정식 공개](https://github.com/poyal/soft-vault/releases/tag/v0.2.0)했다. 보류했던 Windows 클립보드 검사도 통과했고 공개 파일 6개의 재다운로드 해시가 일치한다. [두 PC 결과와 검증 제한](releases/v0.2.0/VERIFICATION.md), [배포 안내](releases/v0.2.0/README.md), [이전 로컬 기록](verification/2026-11-09-windows-0.2.0.md)을 참고한다.
- `0.1.0+1`의 실제 RTX Windows·Mac M4 검증 결과와 배포 안내는 [0.1.0](releases/v0.1.0/README.md)에 있다.
- Windows 99개, Mac 100개 검사와 각각 별도 profile 4개, 최종 ZIP 설치 사본 검증이 통과했다. [소스 대응·수치·검증 제한](releases/v0.1.0/VERIFICATION.md)을 함께 확인한다.
- 두 플랫폼의 디자인·코덱·잠금·파일 장애·대량 데이터 검사를 실행했다. HDR 파일 디코딩과 물리 HDR 출력은 구분하며 후자는 미검증이다.
- Windows는 코드 서명이 없고 Mac은 로컬 서명이며 Apple Developer ID 서명·공증은 없다. 비공개 저장소의 릴리즈에는 접근 권한이 필요하다.

이전 개발 PC의 결과는 [2026-11-08 Windows 검증 기록](verification/2026-11-08-windows.md)에 보존한다. 새 후보는 템플릿의 모든 항목을 `NOT_RUN`에서 시작한다.

## 문서의 지위

공통 가이드는 운영 기준이며 그 자체가 검사 통과 증거는 아니다. `현재 구현`, `수동 절차`, `미구현`, `미검증`을 구분한다. 다른 프로젝트의 도구·테스트 수·게시 예외를 Soft Vault의 구현이나 권한으로 가져오지 않는다. 후속 빌드·원격 검증·게시 결과는 별도 검증 기록에 남긴다.

`build/`의 로그·캡처·ZIP은 로컬 생성물이다. 해당 링크는 결과를 생성한 작업 공간에서만 열리며, 나중에 파일이 바뀌면 문서에 기록한 해시와 시각을 먼저 대조한다.
