# M3 — F2 사양 치수 검사 + 커넥터 후보 대조

- 요구사항: FR-2.6, FR-2.8 (camsync_MATLAB_Simulink_PRD v0.4)
- 완료 조건: FR-2.6 통과, 커넥터 대조 보고서
- 의존: M1 (board.mat)
- 상태: 완료 (2026-12-21, 사양 항목 16/16 통과, 시험 6/6 통과)

## 파일
| 파일 | 내용 |
|---|---|
| `params_dfm.m` | 제조 한계와 커넥터 후보 치수, 출처 표기 ([doc] 문서 / [ds] 데이터시트 / [est] 추정) |
| `copper_objects.m` | 층별 동박 객체(패드·비아·트랙·폴리곤)를 다각형으로 변환 |
| `poly_distance.m` | 다각형 사이 최소 거리, 겹침 판정 |
| `check_dfm.m` | 선폭, 간격, 드릴, 환상폭, 드릴 간격, J1–J4, 마운팅 홀, 보드 가장자리 검사 |
| `connector_check.m` | J1–J4 후보 부품이 풋프린트에 맞는지 판정 + 보드가 허용하는 몸통 크기 |
| `gerber_simplify.m` | 애퍼처 매크로를 영역으로 바꾼 거버 생성 (RF PCB Toolbox gerberRead용) |
| `run_m3.m` | 전체 실행 → `reports/` |

## 커넥터 후보 추가 방법
`params_dfm.m`의 `d.candidates`에 한 줄 추가: 이름, 피치, 핀 단면 a, b, 모양, 권장 구멍, 몸통 길이, 몸통 깊이, 출처.
NaN으로 두면 결과가 '?'로 나온다.
