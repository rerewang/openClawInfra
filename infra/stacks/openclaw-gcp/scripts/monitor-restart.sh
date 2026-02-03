#!/bin/bash
echo "=========================================="
echo "OpenClaw VM 重启性能监控"
echo "启动时间: $(date '+%Y-%m-%d %H:%M:%S')"
echo "=========================================="
echo ""

echo "⏳ 等待 VM 启动..."
while ! systemctl is-active --quiet google-startup-scripts.service 2>/dev/null; do
    sleep 2
done
echo "✅ VM 启动脚本服务已启动"
echo ""

echo "📊 启动过程时间线:"
echo "----------------------------------------"

START_TIME=$(sudo journalctl -u google-startup-scripts.service -b --no-pager | grep "Starting OpenClaw VM Setup" | head -1 | awk '{print $1" "$2" "$3}')
echo "🚀 启动脚本开始: $START_TIME"

while true; do
    LOGS=$(sudo journalctl -u google-startup-scripts.service -b --no-pager 2>/dev/null)
    
    if echo "$LOGS" | grep -q "Pulling image"; then
        PULL_TIME=$(echo "$LOGS" | grep "Pulling image" | head -1 | awk '{print $1" "$2" "$3}')
        if [ -n "$PULL_TIME" ] && [ "$PULL_TIME" != "$LAST_PULL_TIME" ]; then
            echo "🐳 开始拉取镜像: $PULL_TIME"
            LAST_PULL_TIME="$PULL_TIME"
        fi
    fi
    
    if echo "$LOGS" | grep -q "Image pulled successfully"; then
        PULLED_TIME=$(echo "$LOGS" | grep "Image pulled successfully" | head -1 | awk '{print $1" "$2" "$3}')
        if [ -n "$PULLED_TIME" ] && [ "$PULLED_TIME" != "$LAST_PULLED_TIME" ]; then
            echo "✅ 镜像拉取完成: $PULLED_TIME"
            LAST_PULLED_TIME="$PULLED_TIME"
        fi
    fi
    
    if echo "$LOGS" | grep -q "Image built successfully"; then
        BUILD_TIME=$(echo "$LOGS" | grep "Image built successfully" | head -1 | awk '{print $1" "$2" "$3}')
        if [ -n "$BUILD_TIME" ] && [ "$BUILD_TIME" != "$LAST_BUILD_TIME" ]; then
            echo "🔨 镜像构建完成: $BUILD_TIME"
            LAST_BUILD_TIME="$BUILD_TIME"
        fi
    fi
    
    if echo "$LOGS" | grep -q "Starting OpenClaw service"; then
        SERVICE_TIME=$(echo "$LOGS" | grep "Starting OpenClaw service" | head -1 | awk '{print $1" "$2" "$3}')
        if [ -n "$SERVICE_TIME" ] && [ "$SERVICE_TIME" != "$LAST_SERVICE_TIME" ]; then
            echo "▶️  开始启动服务: $SERVICE_TIME"
            LAST_SERVICE_TIME="$SERVICE_TIME"
        fi
    fi
    
    if echo "$LOGS" | grep -q "OpenClaw VM Setup Complete"; then
        COMPLETE_TIME=$(echo "$LOGS" | grep "OpenClaw VM Setup Complete" | head -1 | awk '{print $1" "$2" "$3}')
        if [ -n "$COMPLETE_TIME" ]; then
            echo "🎉 启动脚本完成: $COMPLETE_TIME"
            break
        fi
    fi
    
    sleep 2
done

echo ""
echo "----------------------------------------"
echo "⏱️  服务启动时间统计"
echo "----------------------------------------"

echo ""
echo "🤖 等待旺旺 (Discord Bot) 登录..."
echo "----------------------------------------"

MAX_WAIT=300
WAITED=0
while [ $WAITED -lt $MAX_WAIT ]; do
    LOGS=$(docker logs openclaw-openclaw-gateway-1 2>&1)
    
    if echo "$LOGS" | grep -q "logged in to discord"; then
        DISCORD_TIME=$(echo "$LOGS" | grep "logged in to discord" | tail -1 | awk '{print substr($1,2)}')
        echo "✅ 旺旺登录成功: $DISCORD_TIME"
        
        BOT_NAME=$(echo "$LOGS" | grep "logged in to discord" | tail -1 | grep -o '@[^)]*')
        echo "   旺旺账号: $BOT_NAME"
        
        echo ""
        echo "=========================================="
        echo "📊 总耗时统计"
        echo "=========================================="
        
        START_TIMESTAMP=$(date -d "$START_TIME" +%s 2>/dev/null || echo "0")
        DISCORD_TIMESTAMP=$(date -d "$DISCORD_TIME" +%s 2>/dev/null || echo "0")
        
        if [ "$START_TIMESTAMP" != "0" ] && [ "$DISCORD_TIMESTAMP" != "0" ]; then
            TOTAL_SECONDS=$((DISCORD_TIMESTAMP - START_TIMESTAMP))
            echo "⏱️  总耗时: ${TOTAL_SECONDS} 秒"
            echo "   (约 $((TOTAL_SECONDS / 60)) 分 $((TOTAL_SECONDS % 60)) 秒)"
        fi
        
        echo ""
        echo "✨ 旺旺已就绪，可以开始聊天了！"
        echo "=========================================="
        break
    fi
    
    if echo "$LOGS" | grep -q "OAuth token.*expired"; then
        echo "❌ 发现 OAuth Token 过期错误！"
        echo "   需要重新认证: openclaw models auth login --provider qwen-portal"
        break
    fi
    
    sleep 5
    WAITED=$((WAITED + 5))
    
    if [ $((WAITED % 30)) -eq 0 ]; then
        echo "   已等待 ${WAITED} 秒..."
    fi
done

if [ $WAITED -ge $MAX_WAIT ]; then
    echo "⏰ 等待超时（5分钟），请手动检查日志"
    echo "   查看日志: docker logs openclaw-openclaw-gateway-1 --tail=50"
fi
