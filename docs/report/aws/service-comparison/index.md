<!-- omit in toc -->

# AWS Service Comparison

AWS サービス間の比較マトリクス。ワークロード特性に基づいたサービス選定の判断材料を提供する。

<!-- omit in toc -->

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-20 | 各比較ドキュメントの定期更新 (2026-12-20 行) を踏まえ確認。各ドキュメントは比較表の列構成を変えず、新サービス・新機能 (Lambda Web Functions、ECS Gateway、ELB for Envoy、ElastiCache の DynamoDB キャッシュ、Athena powered by DuckDB、EBS Multi-AZ / Adaptive Volumes、EventBridge 拡張カスタムイベントバス、Kinesis キュー、MWAA Serverless 等) は各 Guidelines の候補として追記したため、本ファイルの「対象」列は変更なし。リンク先ファイルの存在は変更なし (#911) |
| 2026-11-18 | 各比較ドキュメントの再照合結果 (2026-11-18 行) を踏まえ確認。本ファイルは文書一覧とリンクのみでサービス仕様・料金の記載がなく、リンク先 (評価ルール、Compute、Database、Batch、Gateway、Storage、Messaging、tool-comparison 2 件) のファイルが存在することを確認。内容変更なし (#911)                                                                                                                                                                                 |
| 2026-10-10 | 初版から更新なし。AWS公式ドキュメント・サービス仕様との整合を再確認する必要あり（要レビュー、#911）                                                                                                                                                                                                                                                                                                                                                                   |
| 2026-05-28 | 初版作成                                                                                                                                                                                                                                                                                                                                                                                                                                                              |

## ドキュメント一覧

| ドキュメント                                         | 対象                                                  |
| ---------------------------------------------------- | ----------------------------------------------------- |
| [評価ルール](service-comparison-evaluation-rules.md) | 共通評価基準・スコアリング方式                        |
| [Compute](service-comparison-compute.md)             | EC2, ECS, EKS, App Runner, Lambda                     |
| [Database](service-comparison-database.md)           | RDS, Aurora, DynamoDB, ElastiCache                    |
| [Batch](service-comparison-batch.md)                 | AWS Batch, ECS Scheduled Task, Step Functions, Lambda |
| [Gateway](service-comparison-gateway.md)             | ALB, NLB, API Gateway, CloudFront                     |
| [Storage](service-comparison-storage.md)             | EBS, EFS, S3, FSx                                     |
| [Messaging](service-comparison-messaging.md)         | SQS, SNS, EventBridge, Kinesis, MSK                   |

## 関連ドキュメント

- [tool-comparison 共通評価ルール](../../tool-comparison/tool-comparison-evaluation-rules.md)
- [tool-comparison AWS (ツール比較)](../../tool-comparison/tool-comparison-matrix-aws.md)
