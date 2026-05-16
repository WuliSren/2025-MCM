clear; clc; close all;

%% 1. 数据加载
cd('C:\Users\LCY\Desktop\学习\课余\比赛\美赛\第二次训练题\mcm2025c\2025_Problem_C_Data\2025_Problem_C_Data');

% 读取运动员数据
athletes = readtable('summerOly_athletes.csv');
medal_counts = readtable('summerOly_medal_counts.csv');

%% 2. 计算2020年参赛运动员的能力得分
% 筛选2020年参赛的运动员
athletes_2020 = athletes(athletes.Year == 2016, :);
unique_names_2020 = unique(athletes_2020.Name);

% 使用岭回归得出的固定权重
beta_ridge = [2.8827; 13.6626; 2.1473; 8.6581];  % [能力得分权重; 往届奖牌权重; 东道主优势; 截距]

% 设置参数
P = 0.3829;
weights = [0.8^3, 0.8^2, 0.8^1];  % 对应2008, 2012, 2016，时间越久权重越低
years_to_check = [2008, 2012, 2016];

% 初始化结果表
results = table(unique_names_2020, 'VariableNames', {'Name'});
results.Score_2008 = zeros(height(results), 1);
results.Score_2012 = zeros(height(results), 1);
results.Score_2016 = zeros(height(results), 1);
results.Total_Weighted_Score = zeros(height(results), 1);

% 计算每个运动员的得分
for i = 1:length(unique_names_2020)
    name = unique_names_2020{i};
    
    for j = 1:length(years_to_check)
        year = years_to_check(j);
        
        % 筛选该运动员该年份的记录
        athlete_year_data = athletes(strcmp(athletes.Name, name) & athletes.Year == year, :);
        
        if isempty(athlete_year_data)
            % 未参赛，使用默认值P
            score = P;
        else
            % 计算该年份总得分
            score = 0;
            for k = 1:height(athlete_year_data)
                medal_type = athlete_year_data.Medal{k};
                
                if strcmp(medal_type, 'No medal')
                    score = score + 0;
                elseif strcmp(medal_type, 'Gold')
                    score = score + 3;
                elseif strcmp(medal_type, 'Silver')
                    score = score + 2;
                elseif strcmp(medal_type, 'Bronze')
                    score = score + 1;
                end
            end
        end
        
        % 存储得分
        switch year
            case 2008
                results.Score_2008(i) = score;
            case 2012
                results.Score_2012(i) = score;
            case 2016
                results.Score_2016(i) = score;
        end
    end
    
    % 计算加权总分
    weighted_score = results.Score_2008(i) * weights(1) + ...
                     results.Score_2012(i) * weights(2) + ...
                     results.Score_2016(i) * weights(3);
    results.Total_Weighted_Score(i) = weighted_score;
end

%% 3. 按Team汇总能力得分
% 从2020年数据中获取每个运动员的Team
results.Team = cell(height(results), 1);
for i = 1:height(results)
    name = results.Name{i};
    idx = find(strcmp(athletes_2020.Name, name), 1);
    if ~isempty(idx)
        results.Team{i} = athletes_2020.Team{idx};
    else
        results.Team{i} = 'Unknown';
    end
end

% 按Team分组并计算总和
unique_teams = unique(results.Team);
team_scores = table(unique_teams, 'VariableNames', {'Team'});
team_scores.Total_Score = zeros(height(team_scores), 1);

for i = 1:length(unique_teams)
    team = unique_teams{i};
    team_indices = strcmp(results.Team, team);
    team_scores.Total_Score(i) = sum(results.Total_Weighted_Score(team_indices));
end

team_scores_sorted = sortrows(team_scores, 'Total_Score', 'descend');

%% 4. 准备训练数据（2008, 2012, 2016年数据）
years_train = [2008, 2012, 2016];
train_data = cell(length(years_train), 1);

for y_idx = 1:length(years_train)
    year = years_train(y_idx);
    year_data = medal_counts(medal_counts.Year == year, :);
    train_data{y_idx} = year_data;
end

% 2020年作为目标
target_year = 2020;
target_data = medal_counts(medal_counts.Year == target_year, :);

%% 5. 构建特征矩阵
all_countries = unique(vertcat(train_data{1}.NOC, train_data{2}.NOC, train_data{3}.NOC, target_data.NOC));

% 初始化特征矩阵
X = zeros(length(all_countries), 4);  % 4个特征：能力得分、过去三届奖牌加权、东道主优势、截距项
y_actual = zeros(length(all_countries), 1);  % 实际2020年总奖牌数

% 特征1：能力得分
for i = 1:length(all_countries)
    country = all_countries{i};
    idx = find(strcmp(team_scores_sorted.Team, country));
    if ~isempty(idx)
        X(i, 1) = team_scores_sorted.Total_Score(idx);
    else
        X(i, 1) = 0;
    end
end

% 特征2：过去三届奖牌加权总和（2016, 2012, 2008）
medal_weights = [0.8, 0.8^2, 0.8^3];  % 时间衰减权重
for i = 1:length(all_countries)
    country = all_countries{i};
    weighted_medals = 0;
    
    for y_idx = 1:3
        year_data = train_data{y_idx};
        idx = find(strcmp(year_data.NOC, country));
        if ~isempty(idx)
            weighted_medals = weighted_medals + year_data.Total(idx) * medal_weights(y_idx);
        end
    end
    X(i, 2) = weighted_medals;
end

% 特征3：东道主优势（2020年日本是东道主）
for i = 1:length(all_countries)
    if strcmp(all_countries{i}, 'Japan')  % 2020年东道主
        X(i, 3) = 1;
    else
        X(i, 3) = 0;
    end
end

% 截距项
X(:, 4) = 1;

X_normalized = X;
X_normalized(:, 1:3) = zscore(X(:, 1:3));

% 实际奖牌数
for i = 1:length(all_countries)
    country = all_countries{i};
    idx = find(strcmp(target_data.NOC, country));
    if ~isempty(idx)
        y_actual(i) = target_data.Total(idx);
    else
        y_actual(i) = 0;
    end
end

%% 6. 预测2020年奖牌数
y_pred = X_normalized * beta_ridge;
% 确保预测值为非负
y_pred = max(y_pred, 0);

%% 7. 计算预测不确定性（95%预测区间）
% 使用残差标准差计算预测区间
residuals = y_actual - y_pred;
sigma = std(residuals);
n = length(y_actual);

% 修正预测区间计算
% 计算杠杆值
X_norm_no_intercept = X_normalized(:, 1:3);  % 去掉截距项
H = X_norm_no_intercept * pinv(X_norm_no_intercept' * X_norm_no_intercept) * X_norm_no_intercept';
h_diag = diag(H);  % 杠杆值

% 计算每个观测的标准误差
se = zeros(n, 1);
for i = 1:n
    se(i) = sigma * sqrt(1 + h_diag(i));
end

% 95%预测区间 (t分布)
alpha = 0.05;
t_critical = tinv(1-alpha/2, n-4);  % 4个参数，自由度n-4
y_pred_lower = y_pred - t_critical * se;
y_pred_upper = y_pred + t_critical * se;

% 确保预测区间非负
y_pred_lower = max(y_pred_lower, 0);
y_pred_upper = max(y_pred_upper, 0);
%% 8. 评估指标
% 计算R?
SS_res = sum((y_actual - y_pred).^2);
SS_tot = sum((y_actual - mean(y_actual)).^2);
R2 = 1 - SS_res / SS_tot;

% 平均绝对误差
MAE = mean(abs(y_actual - y_pred));

% 均方根误差
RMSE = sqrt(mean((y_actual - y_pred).^2));

% 平均绝对百分比误差
non_zero_idx = y_actual > 0;
MAPE = 100 * mean(abs((y_actual(non_zero_idx) - y_pred(non_zero_idx)) ./ y_actual(non_zero_idx)));

fprintf('=== 2020年奖牌数预测评估 ===\n');
fprintf('使用岭回归权重预测结果：\n');
fprintf('R?: %.4f\n', R2);
fprintf('平均绝对误差(MAE): %.2f\n', MAE);
fprintf('均方根误差(RMSE): %.2f\n', RMSE);
fprintf('平均绝对百分比误差(MAPE): %.1f%%\n', MAPE);
fprintf('残差标准差: %.2f\n', sigma);
fprintf('95%%预测区间宽度平均值: %.2f\n', mean(y_pred_upper - y_pred_lower));

%% 9. 显示预测结果
predictions = table(all_countries, y_pred, y_pred_lower, y_pred_upper, y_actual, ...
    'VariableNames', {'Country', 'Predicted_Medals', 'Pred_Lower_95', 'Pred_Upper_95', 'Actual_Medals'});
predictions.Error = predictions.Predicted_Medals - predictions.Actual_Medals;
predictions.Coverage = (predictions.Actual_Medals >= predictions.Pred_Lower_95) & ...
                       (predictions.Actual_Medals <= predictions.Pred_Upper_95);

% 计算预测区间覆盖率
coverage_rate = 100 * sum(predictions.Coverage) / height(predictions);
fprintf('95%%预测区间覆盖率: %.1f%%\n', coverage_rate);

% 按预测奖牌数排序
predictions_sorted = sortrows(predictions, 'Predicted_Medals', 'descend');

disp('2020年奖牌数预测结果（前20名）：');
disp(predictions_sorted(1:min(20, height(predictions_sorted)), [1:5, 7]));

%% 10. 可视化
figure('Position', [100, 100, 1400, 600]);

% 子图1：预测 vs 实际
subplot(1,3,1);
scatter(y_actual, y_pred, 50, 'filled');
hold on;
plot([0 max(y_actual)], [0 max(y_actual)], 'r--', 'LineWidth', 2);
xlabel('实际奖牌数');
ylabel('预测奖牌数');
title(sprintf('2020年预测结果 (R?=%.3f)', R2));
grid on;

% 子图2：预测区间
subplot(1,3,2);
top_n = min(15, height(predictions_sorted));
errorbar(1:top_n, predictions_sorted.Predicted_Medals(1:top_n), ...
         predictions_sorted.Predicted_Medals(1:top_n) - predictions_sorted.Pred_Lower_95(1:top_n), ...
         predictions_sorted.Pred_Upper_95(1:top_n) - predictions_sorted.Predicted_Medals(1:top_n), ...
         'o', 'LineWidth', 1.5);
hold on;
plot(1:top_n, predictions_sorted.Actual_Medals(1:top_n), 'r*', 'MarkerSize', 8);
set(gca, 'XTick', 1:top_n, 'XTickLabel', predictions_sorted.Country(1:top_n));
xlabel('国家');
ylabel('奖牌数');
title('2020年预测奖牌数及95%预测区间');
legend('预测值±95%区间', '实际值', 'Location', 'best');
grid on;
xtickangle(45);

% 子图3：残差分布
subplot(1,3,3);
histogram(residuals, 20, 'Normalization', 'probability');
xlabel('残差（实际-预测）');
ylabel('频率');
title('残差分布');
hold on;
xline(0, 'r--', 'LineWidth', 2);
xline(mean(residuals), 'g--', 'LineWidth', 2, 'DisplayName', sprintf('均值=%.2f', mean(residuals)));
grid on;
legend;

%% 11. 保存结果
writetable(predictions_sorted, 'predictions_2020_with_uncertainty.csv');