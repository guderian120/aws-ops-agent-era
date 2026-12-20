data "archive_file" "app" {
  type        = "zip"
  source_dir  = var.source_dir
  output_path = "${path.module}/build/${var.name_prefix}.zip"
  excludes = [
    "tests",
    "__pycache__",
    "api/__pycache__",
    "common/__pycache__",
    "enrich/__pycache__",
  ]
}

locals {
  api_function_name    = "${var.name_prefix}-api"
  enrich_function_name = "${var.name_prefix}-enrich"

  tracing_enabled = var.enable_tracing && var.adot_layer_arn != ""

  # Verified against the CloudWatch OTLP / ADOT docs (Dec 2026):
  #   traces  https://xray.<region>.amazonaws.com/v1/traces
  #   metrics https://monitoring.<region>.amazonaws.com/v1/metrics
  #   logs    https://logs.<region>.amazonaws.com/v1/logs
  # The AWS-managed OpenTelemetry layer for Python uses /opt/otel-instrument.
  # Application Signals is explicitly disabled to avoid duplicate ingestion cost.
  otel_endpoints = merge(
    {
      OTEL_PYTHON_DISTRO                   = "aws_distro"
      OTEL_PYTHON_CONFIGURATOR             = "aws_configurator"
      OTEL_AWS_APPLICATION_SIGNALS_ENABLED = "false"
      OTEL_METRICS_EXPORTER                = var.otlp_metrics_endpoint != "" ? "otlp" : "none"
      OTEL_LOGS_EXPORTER                   = var.otlp_logs_endpoint != "" ? "otlp" : "none"
      OTEL_TRACES_SAMPLER                  = "parentbased_traceidratio"
      OTEL_TRACES_SAMPLER_ARG              = var.otel_traces_sampler_arg
      OTEL_PROPAGATORS                     = "xray,tracecontext,baggage"
      AWS_LAMBDA_EXEC_WRAPPER              = "/opt/otel-instrument"
    },
    var.otlp_traces_endpoint != "" ? {
      OTEL_TRACES_EXPORTER               = "otlp"
      OTEL_EXPORTER_OTLP_TRACES_ENDPOINT = var.otlp_traces_endpoint
      OTEL_EXPORTER_OTLP_TRACES_PROTOCOL = "http/protobuf"
    } : {},
    var.otlp_metrics_endpoint != "" ? {
      OTEL_METRICS_EXPORTER               = "otlp"
      OTEL_EXPORTER_OTLP_METRICS_ENDPOINT = var.otlp_metrics_endpoint
      OTEL_EXPORTER_OTLP_METRICS_PROTOCOL = "http/protobuf"
    } : {},
    var.otlp_logs_endpoint != "" ? {
      OTEL_LOGS_EXPORTER                               = "otlp"
      OTEL_EXPORTER_OTLP_LOGS_ENDPOINT                 = var.otlp_logs_endpoint
      OTEL_EXPORTER_OTLP_LOGS_PROTOCOL                 = "http/protobuf"
      OTEL_PYTHON_LOGGING_AUTO_INSTRUMENTATION_ENABLED = "true"
    } : {},
    var.otel_log_group != "" ? {
      OTEL_EXPORTER_OTLP_LOGS_HEADERS = "x-aws-log-group=${var.otel_log_group},x-aws-log-stream=${var.otel_log_stream}"
    } : {},
  )

  api_base_env = {
    SERVICE_NAME           = var.service_name
    DEPLOYMENT_ENVIRONMENT = var.environment
    ORDERS_TABLE_NAME      = var.table_name
    ENRICH_FUNCTION_NAME   = local.enrich_function_name
    LOG_FORMAT             = var.log_format
    FAIL_MODE              = var.fail_mode
    FAIL_SLOW_SECONDS      = tostring(var.fail_slow_seconds)
    MAX_PAGE_SIZE          = tostring(var.max_page_size)
  }

  enrich_base_env = {
    SERVICE_NAME           = "${var.service_name}-enrich"
    DEPLOYMENT_ENVIRONMENT = var.environment
    ORDERS_TABLE_NAME      = var.table_name
    LOG_FORMAT             = var.log_format
    FAIL_MODE              = var.fail_mode
    FAIL_SLOW_SECONDS      = tostring(var.fail_slow_seconds)
    MAX_PAGE_SIZE          = tostring(var.max_page_size)
  }

  api_tracing_env = local.tracing_enabled ? merge(local.otel_endpoints, {
    OTEL_SERVICE_NAME        = var.service_name
    OTEL_RESOURCE_ATTRIBUTES = "service.name=${var.service_name},deployment.environment=${var.environment},service.version=${var.service_version},aws.log.group.names=/aws/lambda/${local.api_function_name}"
  }) : {}

  enrich_tracing_env = local.tracing_enabled ? merge(local.otel_endpoints, {
    OTEL_SERVICE_NAME        = "${var.service_name}-enrich"
    OTEL_RESOURCE_ATTRIBUTES = "service.name=${var.service_name}-enrich,deployment.environment=${var.environment},service.version=${var.service_version},aws.log.group.names=/aws/lambda/${local.enrich_function_name}"
  }) : {}

  api_env    = merge(local.api_base_env, local.api_tracing_env, var.environment_variables)
  enrich_env = merge(local.enrich_base_env, local.enrich_tracing_env, var.environment_variables)

  api_layers    = local.tracing_enabled ? [var.adot_layer_arn] : []
  enrich_layers = local.tracing_enabled ? [var.adot_layer_arn] : []
}

resource "aws_cloudwatch_log_group" "api" {
  name              = "/aws/lambda/${local.api_function_name}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

resource "aws_cloudwatch_log_group" "enrich" {
  name              = "/aws/lambda/${local.enrich_function_name}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

resource "aws_cloudwatch_log_group" "otel" {
  count             = var.otel_log_group != "" ? 1 : 0
  name              = var.otel_log_group
  retention_in_days = var.log_retention_days
  tags              = var.tags
}

resource "aws_iam_role" "lambda" {
  name = "${var.name_prefix}-lambda"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      },
    ]
  })

  tags = var.tags
}

resource "aws_iam_role_policy" "lambda" {
  name = "${var.name_prefix}-lambda"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "WriteOwnLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
        ]
        Resource = concat(
          [
            "${aws_cloudwatch_log_group.api.arn}:*",
            "${aws_cloudwatch_log_group.enrich.arn}:*",
          ],
          var.otel_log_group != "" ? ["${aws_cloudwatch_log_group.otel[0].arn}:*"] : [],
        )
      },
      {
        Sid    = "OrdersTable"
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:GetItem",
          "dynamodb:Query",
          "dynamodb:BatchGetItem",
          "dynamodb:UpdateItem",
        ]
        Resource = [
          var.table_arn,
          "${var.table_arn}/index/*",
        ]
      },
      {
        Sid      = "InvokeSecondHop"
        Effect   = "Allow"
        Action   = "lambda:InvokeFunction"
        Resource = aws_lambda_function.enrich.arn
      },
      {
        Sid    = "Telemetry"
        Effect = "Allow"
        Action = [
          "xray:PutTraceSegments",
          "xray:PutTelemetryRecords",
          "xray:GetSamplingRules",
          "xray:GetSamplingTargets",
          "cloudwatch:PutMetricData",
          "logs:CreateLogGroup",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams",
        ]
        Resource = "*"
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "application_signals" {
  count = local.tracing_enabled ? 1 : 0

  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchLambdaApplicationSignalsExecutionRolePolicy"
}

resource "aws_lambda_function" "enrich" {
  function_name    = local.enrich_function_name
  role             = aws_iam_role.lambda.arn
  handler          = var.enrich_handler
  runtime          = var.runtime
  architectures    = [var.architecture]
  memory_size      = var.memory_size
  timeout          = var.timeout
  filename         = data.archive_file.app.output_path
  source_code_hash = data.archive_file.app.output_base64sha256
  layers           = local.enrich_layers

  environment {
    variables = local.enrich_env
  }

  tracing_config {
    mode = var.enable_xray_active_tracing ? "Active" : "PassThrough"
  }

  depends_on = [aws_cloudwatch_log_group.enrich]

  tags = var.tags
}

resource "aws_lambda_function" "api" {
  function_name    = local.api_function_name
  role             = aws_iam_role.lambda.arn
  handler          = var.api_handler
  runtime          = var.runtime
  architectures    = [var.architecture]
  memory_size      = var.memory_size
  timeout          = var.timeout
  filename         = data.archive_file.app.output_path
  source_code_hash = data.archive_file.app.output_base64sha256
  layers           = local.api_layers

  environment {
    variables = local.api_env
  }

  tracing_config {
    mode = var.enable_xray_active_tracing ? "Active" : "PassThrough"
  }

  depends_on = [aws_cloudwatch_log_group.api]

  lifecycle {
    precondition {
      condition     = !var.enable_tracing || var.adot_layer_arn != ""
      error_message = "enable_tracing requires a non-empty adot_layer_arn. Set it in the scenario tfvars or use a supported region."
    }
  }

  tags = var.tags
}

resource "aws_apigatewayv2_api" "http" {
  name          = "${var.name_prefix}-http"
  protocol_type = "HTTP"
  tags          = var.tags
}

resource "aws_apigatewayv2_integration" "api" {
  api_id                 = aws_apigatewayv2_api.http.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.api.invoke_arn
  payload_format_version = "2.0"
  timeout_milliseconds   = 29000
}

resource "aws_apigatewayv2_route" "create_order" {
  api_id    = aws_apigatewayv2_api.http.id
  route_key = "POST /orders"
  target    = "integrations/${aws_apigatewayv2_integration.api.id}"
}

resource "aws_apigatewayv2_route" "get_order" {
  api_id    = aws_apigatewayv2_api.http.id
  route_key = "GET /orders/{id}"
  target    = "integrations/${aws_apigatewayv2_integration.api.id}"
}

resource "aws_apigatewayv2_route" "list_orders" {
  api_id    = aws_apigatewayv2_api.http.id
  route_key = "GET /orders"
  target    = "integrations/${aws_apigatewayv2_integration.api.id}"
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.http.id
  name        = "$default"
  auto_deploy = true

  default_route_settings {
    throttling_burst_limit = var.throttle_burst_limit
    throttling_rate_limit  = var.throttle_rate_limit
  }

  tags = var.tags
}

resource "aws_lambda_permission" "apigw" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.api.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.http.execution_arn}/*/*"
}
