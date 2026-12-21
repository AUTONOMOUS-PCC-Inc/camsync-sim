# M5 — F3 동기 타이밍 (FR-3.1 ~ FR-3.6, FR-3.8)

실행: `run_m5.m` (약 50초). 테스트: `runtests('M5_F3_timing/tests')` — 6/6 통과.
모든 값은 `params_timing.m` 한곳에 있고, 값마다 출처 표시가 붙어 있다: [DS] 데이터시트, [MEAS] 볼트 실측, [M4] M4 계산, [BOM] 부품 목록, [EST] 추정.

## 파일
| 파일 | 역할 |
|---|---|
| params_timing.m | ESP32 타이머, 2N2222A, 카메라, PPS/GPRMC, Line1 RC, 몬테카를로 설정. M4 결과(배선 지연)를 자동으로 읽음 |
| phase_series.m | FR-3.1 타이머 ISR 모델: FSYNC 10 Hz + PPS 1 Hz, ISR 지터, 수정 ppm |
| trigger_path.m | FR-3.2/3.3 FSYNC → Line0 지연 (배선 + 베이스 RC + 전하제어 스위칭) |
| skew_mc.m | FR-3.4 채널 간 스큐 몬테카를로 (1000 보드 × 100 프레임) |
| gprmc_check.m | FR-3.5 GPRMC 송신 창, 보율 오차 |
| line1_rc.m / line1_model.m | FR-3.6 Line1 귀환 RC 손계산 / Simscape 모델 (camsync_line1.slx) |
| e4_predict.m | FR-3.8 실험 E4 예측표 (Line1 극성 두 경우) |
| build_timing_model.m / sim_timing_model.m | Simulink 공칭 모델 (camsync_timing.slx), 1 µs 고정 스텝 |

## 주요 결과
- FR-3.1: FSYNC 간격 100 ms ± 2 µs, PPS는 FSYNC보다 항상 1 µs 뒤(같은 ISR). 수정 ±10 ppm이면 10분에 ±6 ms 표류(FSYNC·PPS가 함께 움직여 둘 사이 위상은 유지)
- FR-3.2: 베이스 2.32 mA, 컬렉터 22.5 mA, 강제 β 9.7(깊은 포화). FSYNC → Line0 켜짐 29 ns, 꺼짐 552 ns(축적 시간 491 ns)
- FR-3.4 스큐 (99.7 백분위)
  - 보드만: 25 ns — 목표 10 µs의 1/400
  - 카메라 포함, 보정 전: 10.6 µs — 카메라별 트리거→노출 지연(4.5~13 µs)이 지배
  - 카메라별 고정 지연 보정 후: 2.6 µs
- FR-3.5: GPRMC 75.0 ms, PPS 후 50 → 125 ms에 끝남(기준 300 ms). 보율 오차 12.5 ppm(UART 허용 2.6 %)
- FR-3.6: 노드 하강 1.44 µs / 상승 64.2 µs. Simscape와 손계산 차이 0.02 % 이내. 부품 공차 범위 1.24–1.65 / 55–74 µs
- Simulink 모델 vs 계산 엔진: 노출 시점 차 0.47 µs (1 µs 스텝 양자화)

## 해석 메모
- 볼트의 트리거→노출 지연(4.5~13 µs)이 펌웨어가 기록한 Line1 하강 에지에서 나온 값이라면, 기록 에지가 노출 시작 근처라는 뜻이므로 Line1은 "노출 중 옵토 켜짐"(경우 A)일 가능성이 높다. 경우 B였다면 노출 시간(ms) 단위로 나왔어야 한다. E4에서 확인.
- 하강 에지 지연이 크지만(552 ns) 카메라는 Line0 상승(전류 켜짐)에서 트리거되므로 동기에는 영향 없음.

## 가정·한계
- 추정값: ESP32 수정 ±10 ppm, FSYNC/PPS 펄스 폭, 카메라 프레임 지터 σ 0.5 µs, 옵토 출력 켜짐 2 µs / 꺼짐 20 µs, 옵토 LED Vf 1.2 V, 부품 공차(R 5 %, C 10 %)
- 2N2222A 스위칭은 데이터시트 최대값에서 뽑은 전하제어 시정수의 0.5~1배
- ISR 지터 ±1 µs 균일 분포는 실측(간격 ±1 µs)보다 보수적
- FR-3.7(트랜지스터 수준 모델)은 M6에서 수행 (Simscape Electrical, `../M6_ext/trigger_ckt.m`). 그 결과 이 단계의 컬렉터 22.5 mA는 카메라 입력 내부 저항을 0으로 둔 값이고, 실제 LED 전류는 약 9 mA로 정정됨 (결론은 같음)
