<div align="center">

<img src="assets/banner.svg" alt="camsync sim — trigger board rev B, MATLAB / Simulink. Mechanics, fab rules, signal integrity and sync timing of the camera trigger board, computed from its Gerber files." width="100%">

### 트리거 기판은 덱에 들어가는가, 만들 수 있는가, 네 카메라를 같은 순간에 깨우는가.

카메라 4대와 LiDAR 에 동기 신호를 보내는 기판 **camsync rev B** 를<br>
**거버 파일에서 읽어 기구 · 제조 사양 · 배선 전기 특성 · 동기 타이밍을 계산하는** MATLAB / Simulink 해석 코드와 결과.

![Status](https://img.shields.io/badge/상태-M1–M6%20완료-16A34A?style=for-the-badge)
![Board](https://img.shields.io/badge/기판-camsync%20rev%20B-0B1B33?style=for-the-badge)
![MATLAB](https://img.shields.io/badge/MATLAB-R2025b-1E6FD9?style=for-the-badge)
![Tests](https://img.shields.io/badge/시험-M1–M5%2033개%20통과-7C3AED?style=for-the-badge)
![Results](https://img.shields.io/badge/결과-계산값-F59E0B?style=for-the-badge)
![Visibility](https://img.shields.io/badge/저장소-Private-6B7280?style=for-the-badge)

[**무엇에 답하나**](#무엇에-답하나) · [**대상 기판**](#대상-기판) · [**단계**](#단계) · [**주요 결과**](#주요-결과) · [**시작하기**](#시작하기) · [**확인된 것과 아닌 것**](#확인된-것과-아닌-것) · [**로드맵**](#로드맵)

</div>

---

## 무엇에 답하나

기판 하나를 두고 서로 다른 질문 네 가지를 같은 입력(거버 · 드릴 파일)에서 계산한다.

| 질문 | 내용 | 단계 |
|---|---|---|
| **덱에 들어가는가** | 사이버덱 안에서 기판과 부품이 격벽 · 기둥 · LiDAR 박스 · 상판에 닿지 않는가. 진동에서 버티는가. | M2, M6 |
| **만들 수 있는가** | 선폭 · 간격 · 드릴 · 환상폭이 제조 사양 안에 있는가. 카메라 커넥터 후보가 풋프린트에 맞는가. | M3 |
| **신호가 온전한가** | 배선의 임피던스와 지연, 전원 전압 강하, FSYNC 의 링잉, 크로스토크가 기준 안에 있는가. | M4, M6 |
| **같은 순간에 깨우는가** | 한 핀에서 나간 FSYNC 가 카메라 네 대에 닿는 시각이 얼마나 흩어지는가. | M5, M6 |

> 이 저장소의 결과는 계산값이다. 실물 기판에서 잰 값이 아니다.
> 입력값에는 출처를 붙인다 — 문서 · 데이터시트 · 실측 · 추정. 추정으로 넣은 값은 단계별 README 의 "가정 · 한계" 에 적는다.

요구사항 번호(FR-x.y)는 `camsync_MATLAB_Simulink_PRD` v0.4 를 따른다. 그 문서는 이 저장소에 없다.

---

## 대상 기판

| 항목 | 값 |
|---|---|
| **크기** | 139.1 × 139.1 mm |
| **마운팅 홀** | 4개, 지름 3.2 mm, 125 mm 간격 |
| **부품 · 패드 · 넷** | 39 · 175 · 34 |
| **구멍** | 도금 205개(공구 6종), 비도금 4개 |
| **기판 재질** | FR-4, 비유전율 4.4, 두께 1.51 mm, 동박 35 µm |
| **설계 한계** | 신호 선폭 0.25 mm, 전원 선폭 0.50 mm, 간격 0.20 mm, 비아 0.80 / 0.40 mm |
| **카메라 커넥터** | J1 – J4, 피치 3.5 mm, 드릴 1.3 mm, 패드 2.4 mm |
| **트리거 회로** | ESP32 → 1 kΩ → 2N2222A → 150 Ω + 카메라 입력 LED |

<div align="center">
<img src="M1_F2_gerber/reports/f2_board_both.png" alt="거버에서 읽은 camsync rev B 기판의 앞면과 뒷면 동박" width="80%">
</div>

- 기판 위에서 아래로 커넥터 순서는 **J3, J1, J2, J4** 다. 번호 순이 아니다.
- 위 숫자는 M1 이 거버에서 다시 세어 맞춰야 하는 기준값이다 (`data/params_board.m` 의 `p.expect`, `p.rules`).
- 기준 넷리스트 `data/ref/camsync_sch.net` 은 **다시 그린 회로도**에서 뽑은 KiCad 넷리스트다.

---

## 단계

<div align="center">
<img src="assets/pipeline.svg" alt="단계 흐름 — 거버와 드릴 파일을 M1 이 board.mat 으로 만들고, M2 기구, M3 사양 치수, M4 배선 전기 특성이 그것을 읽는다. M5 타이밍은 M4 의 배선 지연을 쓰고, M6 확장 해석은 M2, M3, M4, M5 의 결과를 쓴다." width="100%">
</div>

| 단계 | 폴더 | 요구사항 | 내용 | 시험 |
|:--:|---|:--:|---|:--:|
| **M1** | [`M1_F2_gerber`](M1_F2_gerber) | FR-2.1–2.5, 2.7 | 거버 · 드릴 파서, `board.mat`, 시각화, 넷리스트 대조 | 7 / 7 |
| **M2** | [`M2_F1_mech`](M2_F1_mech) | FR-1.1–1.10 | 사이버덱(확정 STEP 2026-12-14) + 기판 기구 모델, 진동, 높이 간섭 | 9 / 9 |
| **M3** | [`M3_F2_dfm`](M3_F2_dfm) | FR-2.6, 2.8 | 사양 치수 검사 16항목, 커넥터 후보 대조, 단순화 거버 | 6 / 6 |
| **M4** | [`M4_F4_si`](M4_F4_si) | FR-4.1–4.5 | 임피던스 · 지연 · IR 강하 · 링잉 · 크로스토크 | 5 / 5 |
| **M5** | [`M5_F3_timing`](M5_F3_timing) | FR-3.1–3.6, 3.8 | 동기 타이밍, 스큐 몬테카를로, GPRMC, Line1 | 6 / 6 |
| **M6** | [`M6_ext`](M6_ext) | FR-3.7, 4.6, 1.8 | 트랜지스터 소자 모델, 배선 전자기(MoM), 기판 유한요소 | `run_m6` 뒤에 실행 |

단계 폴더마다 `run_mX.m`, `tests/`, `reports/`(결과 CSV · 그림 · 결과정리 PPT), `README.md` 가 있다.
공통 입력은 `data/` 에 있다 — `params_board.m`, `board.mat`, 기준 넷리스트.

---

## 주요 결과

<div align="center">
<img src="assets/results.svg" alt="계산값: 보드 채널 간 스큐 25 ns, 카메라 포함 스큐 보정 후 2.6 µs, 0.25 mm 선로 특성 임피던스 127.7 Ω, 기판 1차 고유진동수 157 Hz" width="100%">
</div>

| 질문 | 결과 | 근거 |
|---|---|---|
| **덱 간섭** | 간섭 없음. 가장 가까운 고체는 기둥 1 (기판 모서리에서 10.0 mm). 상판까지 여유 141 – 172 mm | [M2](M2_F1_mech/README.md) |
| **진동** | 기판 휨 1차 모드 **157 Hz**. 강체 판 + 스탠드오프 모델의 1,351 Hz 보다 훨씬 낮다. 3 g 에서 처짐 44.6 µm, 응력 2.26 MPa | [M6](M6_ext/README.md) |
| **제조 사양** | 16항목 모두 통과 | [M3](M3_F2_dfm/README.md) |
| **선로** | 0.25 mm 선로 Z0 127.7 Ω, 5.74 ps/mm. 전체 배선 MoM 과 위상 차이 0.8 – 2.7° (50 – 300 MHz) | [M4](M4_F4_si/README.md), [M6](M6_ext/README.md) |
| **전원** | IR 강하 +5V 최대 2.52 mV (0.053 %), +3V3 0.134 mV. 기준 2 % | [M4](M4_F4_si/README.md) |
| **FSYNC 링잉** | 오버슈트 1.0 – 10.2 % (상승 2 ns). 도착 편차 0.075 ns | [M4](M4_F4_si/README.md) |
| **트리거 지연** | FSYNC → Line0 켜짐 29 ns, 꺼짐 552 ns. 카메라는 켜짐에서 트리거된다 | [M5](M5_F3_timing/README.md) |
| **채널 간 스큐** | 기판만 25 ns. 카메라 포함 10.6 µs, 카메라별 고정 지연을 보정하면 2.6 µs (99.7 백분위, 목표 10 µs) | [M5](M5_F3_timing/README.md) |

<div align="center">
<img src="M5_F3_timing/reports/m5_skew.png" alt="채널 간 스큐 몬테카를로 결과" width="49%">
<img src="M6_ext/reports/m6_fem_modes.png" alt="기판 유한요소 해석의 고유진동 모드" width="49%">
</div>

- 스큐는 기판이 아니라 **카메라의 트리거 → 노출 지연**(4.5 – 13 µs)이 정한다. 보정 전 값은 목표를 조금 넘는다.
- 157 Hz 는 차량 진동 대역 안이다. 오래 진동을 받는 조건이면 기판 가운데 지지를 더하거나 가진 시험을 하는 것이 좋다.
- 카메라 입력 LED 전류는 M5 에서 22.5 mA 로 두었고, M6 에서 약 9 mA 로 고쳤다. 스큐 결론은 같다.

---

## 시작하기

MATLAB R2025b 기준이다. 거버 원본 폴더가 이 저장소 옆에 있어야 한다.

```
<작업 폴더>/
  camsync_revB_gerber_2026-11-10/    거버 · 드릴 원본. 읽기 전용, 이 저장소에 없다
  camsync_sim/                       이 저장소
```

전체 실행과 단계별 실행.

```matlab
run_all                              % M1 → M6 순서로 모두 다시 계산
run_m1                               % 한 단계만 (run_m1 … run_m6)
runtests('M4_F4_si/tests')           % 한 단계의 수락 시험
```

덱의 STEP 이 바뀌었을 때.

```bash
cd M2_F1_mech
python tools/step_bbox.py <새 STEP> data/deck_step_solids.csv
```

그 뒤 MATLAB 에서 `run_m2` 를 돌린다.

| 단계 | 걸리는 시간 |
|:--:|---|
| M4 | 약 5 – 8분 (Simscape 과도 해석) |
| M5 | 약 50초 |
| M6 | 약 4분. MoM 캐시 `M6_ext/reports/m6_em_cache.mat` 을 지우면 약 10분 더 |

> 거버 폴더의 위치는 `data/params_board.m` 의 `gerberDir` 한 곳에서 정한다. 다른 리비전을 계산하려면 그 줄만 바꾼다.
> `M6_ext/tests` 는 `run_m6` 의 결과를 읽는다. `run_m6` 를 먼저 돌려야 한다.

### 필요한 툴박스

| 툴박스 | 쓰는 곳 |
|---|---|
| Simulink, Simscape | M4 선로 과도 해석, M5 타이밍 모델 · Line1 |
| Simscape Multibody | M2 스탠드오프 모델 |
| Simscape Electrical | M6 트랜지스터 수준 트리거 회로 |
| RF PCB Toolbox, RF Toolbox | M6 배선 전자기(MoM) |
| Partial Differential Equation Toolbox | M6 기판 유한요소 |
| Statistics and Machine Learning, Parallel Computing | 그 밖의 계산 |

### 구성

```
run_all.m                   전체 실행
data/
  params_board.m              경로, 기준값, 설계 한계
  board.mat                   M1 이 만든 기판 데이터
  ref/camsync_sch.net         기준 넷리스트
M1_F2_gerber/               거버 · 드릴 파서, 기판 모델, 넷리스트 대조
M2_F1_mech/                 덱 + 기판 기구, 진동, 높이 간섭
  data/deck_step_solids.csv   STEP 에서 뽑은 고체 133개의 외곽 상자
  tools/step_bbox.py          STEP → CSV
M3_F2_dfm/                  사양 치수 검사, 커넥터 대조
  reports/simplified/         애퍼처 매크로를 영역으로 바꾼 거버
M4_F4_si/                   임피던스, IR 강하, 링잉, 크로스토크
M5_F3_timing/               타이머, 트리거 경로, 스큐, GPRMC, Line1
M6_ext/                     SPICE 트리거 회로, MoM, 유한요소
assets/                     README 용 배너 · 결과 카드 · 단계 흐름도
cache/                      Simulink 캐시. git 에 넣지 않는다
```

---

## 확인된 것과 아닌 것

무엇이 확인됐고 무엇이 아직인지 구분해 둔다.

| | 상태 | 근거 |
|---|---|---|
| **거버를 제대로 읽는가** | 기준값과 일치 | 부품 · 패드 · 넷 · 구멍 수와 기판 크기를 다시 세어 맞춘다. 넷 대조의 기준은 다시 그린 회로도다. |
| **수락 시험** | M1 – M5 33개 통과 | 각 단계 README 에 적힌 2026-12-21 – 22 의 실행 기록이다. |
| **덱 형상** | 확정 STEP | 2026-12-14 확정본에서 뽑았다. STEP 속 기판은 **더미**라 부품 위치는 거버를 쓴다. |
| **선로 모델** | 두 방법이 일치 | M4 의 선로 모델과 M6 의 전체 배선 MoM 이 맞는다. 단독 선로의 `getZ0` 는 154 Ω 으로 다르다(메쉬가 거칠다). |
| **타이밍 모델** | 두 방법이 비슷 | M5 행동 모델이 M6 의 SPICE 모델보다 20 – 30 % 느리게 나온다. 보수적인 쪽이다. |
| **측정과 대조** | **없음** | 실측은 일부 입력값에만 쓰였다. 결과를 실물 기판의 측정과 견준 항목은 없다. |

알려진 문제.

- STEP 속 기판에서 J5 는 실제와 106 mm 떨어진 자리에 있고, 카메라 단자 순서와 ESP32 방향도 다르다. STEP 의 케이블 경로는 실제와 다르다.
- ESP32 출력 저항 30 Ω 과 엣지 1 / 2 / 5 ns, 수정 ±10 ppm, 옵토 지연, 부품 공차는 추정값이다.
- GND 를 이상적인 기준면으로 두었다. 실제 덮임은 50 – 91 % 다. 비아 인덕턴스는 넣지 않았다.
- 크로스토크는 해석식 근사다. 전자기 해석을 하지 않았다.
- 유한요소 해석은 부품 질량 110.1 g 을 판 전체에 고르게 폈다. 무거운 부품이 한쪽에 몰려 있으면 1차 진동수가 더 낮을 수 있다.
- Line1 의 극성(노출 중 옵토 켜짐인가)은 정해지지 않았다. 두 경우의 예측표가 `M5_F3_timing/reports/m5_e4_prediction.csv` 에 있다.

---

## 로드맵

- [x] M1 거버 · 드릴 파서와 넷리스트 대조
- [x] M2 덱 + 기판 기구 모델, 확정 STEP 으로 다시 계산
- [x] M3 사양 치수 검사와 커넥터 후보 대조
- [x] M4 배선 전기 특성
- [x] M5 동기 타이밍과 스큐 몬테카를로
- [x] M6 트랜지스터 소자 모델 · 배선 전자기 · 기판 유한요소
- [ ] FR-1.7 케이블 장력 — 자료 대기
- [ ] 실험 E4 로 Line1 극성 확인
- [ ] 157 Hz 모드 — 가운데 지지 추가 또는 가진 시험
- [ ] ESP32 출력 엣지 실측으로 M4 의 추정값 바꾸기
- [ ] 계산 결과를 실물 기판의 측정과 대조

---

## 출처

**거버 · 드릴** — `camsync_revB_gerber_2026-11-10` 폴더를 읽기만 한다. 이 저장소에는 `M3_F2_dfm/reports/simplified/` 의 단순화 거버 두 장만 있다.

**덱 형상** — 에임의 사이버덱 3D 모델(확정본 2026-12-14) `01_사이버덱_전체조립.step` 에서 고체의 외곽 상자만 뽑아 `M2_F1_mech/data/deck_step_solids.csv` 에 두었다. STEP 파일은 이 저장소에 없다.

**소자 모델** — 2N2222A 는 널리 쓰이는 Gummel-Poon SPICE 값이다. 스위칭 시정수는 데이터시트 최대값에서 구했다.

<div align="center">

<sub>**AUTONOMOUS PCC, Inc.** · (주)오토노머스피씨씨</sub>

</div>
