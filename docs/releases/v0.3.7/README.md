# Soft Vault 0.3.7 보안 업데이트

Windows와 Mac의 내장 재생기를 교체했습니다. 이전 버전의 mpv는 영상 메타데이터를 터미널에 출력할 때 제어 문자를 처리하는 문제가 있었습니다. 0.3.7 설치본은 Windows에서 mpv 0.42.0 계열, Apple Silicon Mac에서 0.41.0을 사용합니다. 썸네일과 영상 분석용 FFmpeg·ffprobe도 양쪽 모두 9.1로 갱신했습니다. [mpv 보안 공지](https://github.com/mpv-player/mpv/security/advisories/GHSA-546v-22c3-7927)

- 다른 기기에서 백업을 가져오면 이 기기에서 연결한 적 없는 영상 폴더는 오프라인으로 표시됩니다. 해당 폴더를 다시 연결한 뒤 사용해 주세요. 복원한 자동 이동 규칙은 직접 켤 수 있습니다. 카탈로그 백업 파일 크기 한도는 64 MiB입니다.
- 휴지통으로 보낼 때 전체 경로를 표시하고 파일을 다시 확인합니다. 중단된 이동이나 업데이트를 복구할 때 원본과 보호 사본의 무결성을 확인합니다. Windows에서 제거할 때 사용자가 설치 폴더에 따로 추가한 파일을 보존합니다.
- 잠금 설정이 손상되거나 재생 정리에 오류가 나도 카탈로그의 잠금 상태를 보호합니다. 외부 이미지를 가져올 때 공개 HTTPS 주소와 이미지 크기를 확인합니다.

## 설치와 업데이트

기존 앱에서는 **설정 → 앱 정보·업데이트 → 지금 확인**에서 다운로드한 뒤 재시작해 주세요.

- [Windows x64 설치 파일](https://github.com/poyal/soft-vault/releases/download/v0.3.7/SoftVault-0.3.7-Windows-x64-Setup.exe)
- [Apple Silicon Mac 설치 파일](https://github.com/poyal/soft-vault/releases/download/v0.3.7/SoftVault-0.3.7-macOS-arm64.dmg)

앱 내 업데이트는 기존 Ed25519 키로 서명했습니다. Windows 설치 파일은 코드 서명이 없으며 Mac 앱은 Apple 공증 없이 로컬 서명으로 배포합니다. [설치·업데이트 검증 기록](https://github.com/poyal/soft-vault/blob/main/docs/releases/v0.3.7/VERIFICATION.md)

## 배포 파일

| 파일 | 바이트 | SHA-256 |
|---|---:|---|
| SoftVault-0.3.7-Windows-x64-Setup.exe | 117585897 | `df6e2b3457391a10e337c8dd9ef33bf285d10bc1496748b01361ce81deb77c8d` |
| SoftVault-0.3.7-Windows-x64-Setup.exe.sha256 | 105 | `acc56ee7e2ec0110f0f7f067c9b937d02b42571b7d84125ceebd715606430e21` |
| SoftVault-0.3.7-macOS-arm64.dmg | 142892982 | `d2f9691283233a4933b86fd51cf464304d6048ced803099b8acf602aef0a3b7b` |
| SoftVault-0.3.7-macOS-arm64.dmg.sha256 | 98 | `7f284e1b4e8d6b7a89962a2a1a357bb124e5c85f0e928f2dc97e0aa3fef570fa` |
| SoftVault-Windows.svupdate | 159534773 | `2bfc9030a488a152fa6ed78795d46a7fb6d1c9565395bf8a22834e8e25861528` |
| SoftVault-macOS-arm64.svupdate | 131856492 | `413ab85a76a9a8c1a2ac551f34c24598be15f3d3a32a4889c21cca2706468999` |
| update.json | 447 | `0264c46e83c40516cb9f3973699f82c51ad2a78e031847ab6e4f05476f937c93` |
| update.json.sig | 88 | `a8a65c07154aa5a6f523f149849518b236c954906d5b8d5dd2945cc994fdaf14` |
