package main

import (
	"log"
	"log/slog"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm/logger"
)

func configureStructuredLogging(service string) {
	handlerOptions := &slog.HandlerOptions{
		ReplaceAttr: func(_ []string, attr slog.Attr) slog.Attr {
			switch attr.Key {
			case slog.TimeKey:
				attr.Key = "timestamp"
			case slog.MessageKey:
				attr.Key = "message"
			case slog.LevelKey:
				attr.Key = "level"
				attr.Value = slog.StringValue(strings.ToLower(attr.Value.String()))
			}
			return attr
		},
	}
	baseLogger := slog.New(slog.NewJSONHandler(os.Stdout, handlerOptions)).With("service", service)
	slog.SetDefault(baseLogger)

	infoWriter := slog.NewLogLogger(baseLogger.Handler(), slog.LevelInfo).Writer()
	log.SetFlags(0)
	log.SetOutput(infoWriter)
	gin.DefaultWriter = infoWriter
	gin.DefaultErrorWriter = slog.NewLogLogger(baseLogger.Handler(), slog.LevelError).Writer()
}

func requestLoggingMiddleware() gin.HandlerFunc {
	return func(c *gin.Context) {
		startedAt := time.Now()
		c.Next()

		path := c.FullPath()
		if path == "" {
			path = c.Request.URL.Path
		}

		logRequest := slog.Info
		if c.Writer.Status() >= http.StatusInternalServerError {
			logRequest = slog.Error
		}
		logRequest("http_request",
			"method", c.Request.Method,
			"path", path,
			"status_code", c.Writer.Status(),
			"duration_ms", float64(time.Since(startedAt).Microseconds())/1000,
		)
	}
}

func logFatal(message string, err error) {
	slog.Error(message, "error", err)
	os.Exit(1)
}

func structuredGormLogger() logger.Interface {
	writer := slog.NewLogLogger(slog.Default().Handler(), slog.LevelWarn)
	return logger.New(writer, logger.Config{
		SlowThreshold:             time.Second,
		LogLevel:                  logger.Warn,
		IgnoreRecordNotFoundError: true,
		ParameterizedQueries:      true,
		Colorful:                  false,
	})
}
