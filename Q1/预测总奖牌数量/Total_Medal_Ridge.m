clear; clc; close all;

%% 1. 数据加载
cd('C:\Users\LCY\Desktop\学习\课余\比赛\美赛\第二次训练题\mcm2025c\2025_Problem_C_Data\2025_Problem_C_Data');

% 读取运动员数据
athletes = readtable('summerOly_athletes.csv');

% 假设数据已读入为table变量 athletes
% 变量名：Name, Sex, Team, NOC, Year, Season, City, Sport, Event, Medal

% 用2020年的参赛名单代替2024年的参赛名单
athletes_2024 = athletes(athletes.Year == 2020, :);
unique_names_2024 = unique(athletes_2024.Name);

% 设置参数
% 使用有效的字段名（无空格），然后在代码中处理
medal_scores = struct('Gold', 3, 'Silver', 2, 'Bronze', 1, 'NoMedal', 0);
% 使用辅助函数计算默认值P
P = calculate_default_score(athletes);
weights = [0.8^3, 0.8^2, 0.8^1];  % 对应2012, 2016, 2020，时间越久权重越低
years_to_check = [2012, 2016, 2020];

% 初始化结果表
results = table(unique_names_2024, 'VariableNames', {'Name'});
results.Score_2012 = zeros(height(results), 1);
results.Score_2016 = zeros(height(results), 1);
results.Score_2020 = zeros(height(results), 1);
results.Total_Weighted_Score = zeros(height(results), 1);

% 计算每个运动员的得分
for i = 1:length(unique_names_2024)
    name = unique_names_2024{i};
    
    for j = 1:length(years_to_check)
        year = years_to_check(j);
        
        % 筛选该运动员该年份的记录
        athlete_year_data = athletes(strcmp(athletes.Name, name) & athletes.Year == year, :);
        
        if isempty(athlete_year_data)
            % 未参赛，使用默认值P
            score = P;
        else
            % 计算该年份总得分（可能参加多个项目）
            score = 0;
            for k = 1:height(athlete_year_data)
                medal_type = athlete_year_data.Medal{k};
                
                % 处理奖牌类型，包括"No medal"情况
                if strcmp(medal_type, 'No medal')
                    score = score + 0;  % 无奖牌得0分
                elseif strcmp(medal_type, 'Gold')
                    score = score + 3;
                elseif strcmp(medal_type, 'Silver')
                    score = score + 2;
                elseif strcmp(medal_type, 'Bronze')
                    score = score + 1;
                else
                    score = score + 0;  % 其他情况得0分
                end
            end
        end
        
        % 存储得分
        switch year
            case 2012
                results.Score_2012(i) = score;
            case 2016
                results.Score_2016(i) = score;
            case 2020
                results.Score_2020(i) = score;
        end
    end
    
    % 计算加权总分
    weighted_score = results.Score_2012(i) * weights(1) + ...
                     results.Score_2016(i) * weights(2) + ...
                     results.Score_2020(i) * weights(3);
    results.Total_Weighted_Score(i) = weighted_score;
end

% 显示部分结果
disp('前10名运动员得分情况：');
disp(results(1:min(10, height(results)), :));

% 按加权总分排序
sorted_results = sortrows(results, 'Total_Weighted_Score', 'descend');
disp('加权总分前10名运动员：');
disp(sorted_results(1:min(10, height(sorted_results)), :));

%% 按Team汇总能力得分

% 从2024年数据中获取每个运动员的Team
results.Team = cell(height(results), 1);
for i = 1:height(results)
    name = results.Name{i};
    % 在2024年数据中找到该运动员的Team
    idx = find(strcmp(athletes_2024.Name, name), 1);
    if ~isempty(idx)
        results.Team{i} = athletes_2024.Team{idx};
    else
        results.Team{i} = 'Unknown';
    end
end

% 按Team分组并计算总和
unique_teams = unique(results.Team);
team_scores = table(unique_teams, 'VariableNames', {'Team'});
team_scores.Total_Score = zeros(height(team_scores), 1);
team_scores.Athlete_Count = zeros(height(team_scores), 1);
team_scores.Average_Score = zeros(height(team_scores), 1);

% 计算每个Team的总得分
for i = 1:length(unique_teams)
    team = unique_teams{i};
    team_indices = strcmp(results.Team, team);
    
    % 总得分
    team_total_score = sum(results.Total_Weighted_Score(team_indices));
    team_scores.Total_Score(i) = team_total_score;
    
    % 运动员数量
    athlete_count = sum(team_indices);
    team_scores.Athlete_Count(i) = athlete_count;
    
    % 平均得分
    team_scores.Average_Score(i) = team_total_score / athlete_count;
end

% 按总得分排序
team_scores_sorted = sortrows(team_scores, 'Total_Score', 'descend');

% 显示结果
disp('按Team汇总的总得分（前20名）：');
disp(team_scores_sorted(1:min(20, height(team_scores_sorted)), :));

% 也可以保存到文件
writetable(team_scores_sorted, 'team_capability_scores.csv');

%% 2. 加载往届奖牌数据
medal_counts = readtable('summerOly_medal_counts.csv');

%% 3. 准备训练数据（2012, 2016, 2020年数据）
% 提取所需年份的数据
years_train = [2012, 2016, 2020, 2024];
train_data = cell(length(years_train)-1, 1);  % 2024年作为目标

for y_idx = 1:length(years_train)-1
    year = years_train(y_idx);
    % 获取该年份所有国家的数据
    year_data = medal_counts(medal_counts.Year == year, :);
    train_data{y_idx} = year_data;
end

% 2024年作为目标
target_year = 2024;
target_data = medal_counts(medal_counts.Year == target_year, :);

%% 4. 构建特征矩阵
% 收集所有国家的唯一列表
all_countries = unique(vertcat(train_data{1}.NOC, train_data{2}.NOC, train_data{3}.NOC, target_data.NOC));

% 初始化特征矩阵和目标向量
X = zeros(length(all_countries), 4);  % 4个特征：能力得分、过去三届奖牌加权、东道主优势、截距项
y = zeros(length(all_countries), 1);  % 目标：2024年总奖牌数

% 特征1：能力得分（从team_scores_sorted获取）
for i = 1:length(all_countries)
    country = all_countries{i};
    idx = find(strcmp(team_scores_sorted.Team, country));
    if ~isempty(idx)
        X(i, 1) = team_scores_sorted.Total_Score(idx);
    else
        X(i, 1) = 0;  % 没有能力得分数据
    end
end

% 特征2：过去三届奖牌加权总和（2020, 2016, 2012）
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

% 特征3：东道主优势
host_country = 'France';

% 遍历所有国家，标记东道主
for i = 1:length(all_countries)
    country = all_countries{i};
    if strcmp(country, host_country)
        X(i, 3) = 1; % 法国标记为1
    else
        X(i, 3) = 0; % 其他国家标记为0
    end
end

% 3. 遍历所有国家，标记东道主
for i = 1:length(all_countries)
    country = all_countries{i};
    % 严格匹配（如需兼容代码/FRA等，可加标准化逻辑）
    if ~isempty(host_country) && strcmp(country, host_country)
        X(i, 3) = 1; % 东道主标记为1
    else
        X(i, 3) = 0; % 非东道主标记为0
    end
end

% 截距项
X(:, 4) = 1;

% 目标值：2024年总奖牌数
for i = 1:length(all_countries)
    country = all_countries{i};
    idx = find(strcmp(target_data.NOC, country));
    if ~isempty(idx)
        y(i) = target_data.Total(idx);
    else
        y(i) = 0;  % 2024年没有获得奖牌
    end
end

%% 5. 岭回归拟合
% 标准化特征（除了截距项）
X_normalized = X;
X_normalized(:, 1:3) = zscore(X(:, 1:3));

% 使用交叉验证选择最佳lambda
lambda_range = logspace(-4, 4, 100);
cv_mse = zeros(length(lambda_range), 1);

for l_idx = 1:length(lambda_range)
    lambda = lambda_range(l_idx);
    
    % 5折交叉验证
    cv = cvpartition(length(y), 'KFold', 5);
    mse_folds = zeros(5, 1);
    
    for fold = 1:5
        train_idx = training(cv, fold);
        test_idx = test(cv, fold);
        
        % 岭回归系数
        beta = (X_normalized(train_idx, :)' * X_normalized(train_idx, :) + lambda * eye(4)) \ ...
               (X_normalized(train_idx, :)' * y(train_idx));
        
        % 预测
        y_pred = X_normalized(test_idx, :) * beta;
        
        % 计算MSE
        mse_folds(fold) = mean((y_pred - y(test_idx)).^2);
    end
    
    cv_mse(l_idx) = mean(mse_folds);
end

% 选择最佳lambda
[~, best_idx] = min(cv_mse);
best_lambda = lambda_range(best_idx);
fprintf('最佳lambda值: %.6f\n', best_lambda);

% 使用最佳lambda拟合全部数据
beta_ridge = (X_normalized' * X_normalized + best_lambda * eye(4)) \ (X_normalized' * y);

%% 6. 预测和评估
y_pred = X_normalized * beta_ridge;

% 计算R?
SS_res = sum((y - y_pred).^2);
SS_tot = sum((y - mean(y)).^2);
R2 = 1 - SS_res / SS_tot;

fprintf('岭回归模型R?: %.4f\n', R2);
fprintf('模型系数:\n');
fprintf('  能力得分权重: %.4f\n', beta_ridge(1));
fprintf('  往届奖牌权重: %.4f\n', beta_ridge(2));
fprintf('  东道主优势: %.4f\n', beta_ridge(3));
fprintf('  截距: %.4f\n', beta_ridge(4));

%% 7. 显示预测结果（前20名）
predictions = table(all_countries, y_pred, y, 'VariableNames', {'Country', 'Predicted_Medals', 'Actual_Medals'});
predictions.Error = predictions.Predicted_Medals - predictions.Actual_Medals;
predictions_sorted = sortrows(predictions, 'Predicted_Medals', 'descend');

disp('2024年奖牌数预测结果（前20名）：');
disp(predictions_sorted(1:min(20, height(predictions_sorted)), :));

% 计算平均绝对误差
MAE = mean(abs(predictions_sorted.Error));
fprintf('平均绝对误差(MAE): %.2f\n', MAE);

%% 8. 可视化
figure;
subplot(1,2,1);
scatter(y, y_pred, 50, 'filled');
hold on;
plot([0 max(y)], [0 max(y)], 'r--', 'LineWidth', 2);
xlabel('实际奖牌数');
ylabel('预测奖牌数');
title(sprintf('岭回归预测结果 (R?=%.3f)', R2));
grid on;

subplot(1,2,2);
bar(predictions_sorted.Predicted_Medals(1:15));
set(gca, 'XTickLabel', predictions_sorted.Country(1:15));
xlabel('国家');
ylabel('预测奖牌数');
title('2024年奖牌数预测前15名');
grid on;
xtickangle(45);
%% 辅助函数（用于计算新将得分P）
function P = calculate_default_score(athletes)
    % 计算默认值P：2020年中那些在前三次比赛（2016, 2012, 2008）
    % 都未出现的选手在2020年所得分数的平均值
    
    % 筛选2020年参赛的所有运动员
    athletes_2020 = athletes(athletes.Year == 2020, :);
    unique_names_2020 = unique(athletes_2020.Name);
    
    % 需要检查的前三届年份
    prev_years = [2008, 2012, 2016];
    
    % 存储符合条件的运动员得分
    scores = [];
    
    % 遍历2020年所有运动员
    for i = 1:length(unique_names_2020)
        name = unique_names_2020{i};
        
        % 检查该运动员是否在前三届比赛中出现过
        appeared_in_prev_years = false;
        for year = prev_years
            % 检查该运动员是否在该年份出现过
            if any(strcmp(athletes.Name, name) & athletes.Year == year)
                appeared_in_prev_years = true;
                break;  % 只要在任意一届出现过，就不符合条件
            end
        end
        
        % 如果在前三届都未出现，则计算该运动员2020年的得分
        if ~appeared_in_prev_years
            % 获取该运动员2020年的所有比赛记录
            athlete_2020_data = athletes(strcmp(athletes.Name, name) & athletes.Year == 2020, :);
            
            % 计算该运动员2020年总得分
            score_2020 = 0;
            for k = 1:height(athlete_2020_data)
                medal_type = athlete_2020_data.Medal{k};
                
                % 根据奖牌类型计算得分
                if strcmp(medal_type, 'Gold')
                    score_2020 = score_2020 + 3;
                elseif strcmp(medal_type, 'Silver')
                    score_2020 = score_2020 + 2;
                elseif strcmp(medal_type, 'Bronze')
                    score_2020 = score_2020 + 1;
                end
                % No medal不增加分数，所以不需要特殊处理
            end
            
            % 存储得分
            scores = [scores; score_2020];
        end
    end
    
    % 计算平均得分作为默认值P
    if ~isempty(scores)
        P = mean(scores);
        fprintf('找到%d名符合条件的运动员\n', length(scores));
        fprintf('这些运动员在2020年的平均得分为：%.4f\n', P);
        fprintf('得分范围：%.0f - %.0f\n', min(scores), max(scores));
    else
        P = 0;  % 如果没有符合条件的运动员，使用0作为默认值
        fprintf('未找到符合条件的运动员，使用默认值P=0\n');
    end
end