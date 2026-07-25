# PNG to ITE Converter - Linux Build

## 원본 파일 수정 없이 Linux에서 빌드

이 패키지는 원본 파일(`build\_yocto.sh`, `build\_ucl.sh`, `png\_to\_ite.c`, `itgconv\_compat.c`)을 **전혀 수정하지 않고** Linux에서 빌드할 수 있도록 환경을 설정합니다.

## 빠른 시작

```bash
# 의존성 설치 (Ubuntu/Debian)
sudo apt update
sudo apt install build-essential wget curl libpng-dev zlib1g-dev

# 빌드
chmod +x \*.sh
./quick\_build.sh









사용법

bash

./png\_to\_ite <input.png> \[options]

옵션

\--target ite|ite\_itg : 출력 포맷 (기본: ite\_itg)



\--out <file> : 출력 파일 경로



\--lossy <1-100> : 손실 압축 품질



\--rgb565 : RGB565 사용



\--dat-header : guicreator 헤더 추가



예제

bash

\# ITE 포맷

./png\_to\_ite image.png --target ite



\# ITE\_ITG 포맷

./png\_to\_ite image.png --target ite\_itg



\# RGB565 + 데이타 헤더

./png\_to\_ite image.png --target ite\_itg --rgb565 --dat-header

빌드 과정

setup\_env.sh가 Linux용 환경 변수 설정



build\_ucl.sh가 UCL 라이브러리 빌드 (원본 그대로)



build\_yocto.sh가 실행되지만, 환경 변수로 인해 native 빌드로 동작



파일 설명

파일	설명	수정 여부

png\_to\_ite.c	메인 변환 도구	❌ 수정 없음

itgconv\_compat.c	ITG 포맷 변환기	❌ 수정 없음

build\_ucl.sh	UCL 라이브러리 빌드	❌ 수정 없음

build\_yocto.sh	Yocto 빌드 스크립트	❌ 수정 없음

setup\_env.sh	Linux 환경 설정	✨ 새 파일

build\_native.sh	빌드 래퍼	✨ 새 파일

quick\_build.sh	원클릭 빌드	✨ 새 파일

Makefile	Makefile 지원	✨ 새 파일

문제 해결

libpng not found

bash

sudo apt install libpng-dev

UCL download failed

스크립트가 자동으로 다운로드합니다. 네트워크가 안되면 수동으로:



bash

wget -O /tmp/ucl-1.03.tar.gz https://www.oberhumer.com/opensource/ucl/download/ucl-1.03.tar.gz

Permission denied

bash

chmod +x \*.sh

