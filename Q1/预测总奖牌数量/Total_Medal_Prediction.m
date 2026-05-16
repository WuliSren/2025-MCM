clear; clc; close all;

%% 1. 数据加载
cd('C:\Users\LCY\Desktop\学习\课余\比赛\美赛\第二次训练题\mcm2025c\2025_Problem_C_Data\2025_Problem_C_Data');

% 读取运动员数据
athletes = readtable('summerOly_athletes.csv');
medal_counts = readtable('summerOly_medal_counts.csv');

%% 2. 计算2028年参赛运动员的能力得分
% 筛选2028年参赛的运动员
athletes_2028 = athletes(athletes.Year == 2024, :);
unique_names_2028 = unique(athletes_2028.Name);

% 使用岭回归得出的固定权重
beta_ridge = [2.8827; 13.6626; 2.1473; 8.6581];  % [能力得分权重; 往届奖牌权重; 东道主优势; 截距]

% 设置参数
P = 0.3829;
weights = [0.8^3, 0.8^2, 0.8^1];  % 对应2016, 2020, 2024，时间越久权重越低
years_to_check = [2016, 2020, 2024];

% 初始化结果表
results = table(unique_names_2028, 'VariableNames', {'Name'});
results.Score_2016 = zeros(height(results), 1);
results.Score_2020 = zeros(height(results), 1);
results.Score_2024 = zeros(height(results), 1);
results.Total_Weighted_Score = zeros(height(results), 1);

% 计算每个运动员的得分
for i = 1:length(unique_names_2028)
    name = unique_names_2028{i};
    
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
            case 2016
                results.Score_2016(i) = score;
            case 2020
                results.Score_2020(i) = score;
            case 2024
                results.Score_2024(i) = score;
        end
    end
    
    % 计算加权总分
    weighted_score = results.Score_2016(i) * weights(1) + ...
                     results.Score_2020(i) * weights(2) + ...
                     results.Score_2024(i) * weights(3);
    results.Total_Weighted_Score(i) = weighted_score;
end

%% 3. 按Team汇总能力得分
% 从2028年数据中获取每个运动员的Team
results.Team = cell(height(results), 1);
for i = 1:height(results)
    name = results.Name{i};
    idx = find(strcmp(athletes_2028.Name, name), 1);
    if ~isempty(idx)
        results.Team{i} = athletes_2028.Team{idx};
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

%% 4. 准备训练数据（2016, 2020, 2024年数据）
years_train = [2016, 2020, 2024];
train_data = cell(length(years_train), 1);

for y_idx = 1:length(years_train)
    year = years_train(y_idx);
    year_data = medal_counts(medal_counts.Year == year, :);
    train_data{y_idx} = year_data;
end

% 2028年作为目标
target_year = 2028;
target_data = medal_counts(medal_counts.Year == target_year, :);

%% 5. 构建特征矩阵
all_countries = unique(vertcat(train_data{1}.NOC, train_data{2}.NOC, train_data{3}.NOC, target_data.NOC));

% 初始化特征矩阵
X = zeros(length(all_countries), 4);  % 4个特征：能力得分、过去三届奖牌加权、东道主优势、截距项
y_actual = zeros(length(all_countries), 1);  % 实际2028年总奖牌数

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

% 特征2：过去三届奖牌加权总和（2024, 2020, 2016）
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
for i = 1:length(all_countries)
    if strcmp(all_countries{i}, 'United States')  % 2028年东道主
        X(i, 3) = 1;
    else
        X(i, 3) = 0;
    end
end

% 截距项
X(:, 4) = 1;

X_normalized = X;
X_normalized(:, 1:3) = zscore(X(:, 1:3));

%% 6. 预测2028年奖牌数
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

%% 9. 显示预测结果
predictions = table(all_countries, y_pred, y_pred_lower, y_pred_upper, y_actual, ...
    'VariableNames', {'Country', 'Predicted_Medals', 'Pred_Lower_95', 'Pred_Upper_95', 'Actual_Medals'});
predictions.Error = predictions.Predicted_Medals - predictions.Actual_Medals;
predictions.Coverage = (predictions.Actual_Medals >= predictions.Pred_Lower_95) & ...
                       (predictions.Actual_Medals <= predictions.Pred_Upper_95);

% 按预测奖牌数排序
predictions_sorted = sortrows(predictions, 'Predicted_Medals', 'descend');

disp('2028年奖牌数预测结果（前20名）：');
disp(predictions_sorted(1:min(20, height(predictions_sorted)), [1:5, 7]));

%% 11. 保存结果
writetable(predictions_sorted, 'predictions_2028_with_uncertainty.csv');

%% 12. 比较2028年预测结果与2024年实际结果
% 获取2024年的实际奖牌数据
year_2024 = 2024;
data_2024 = medal_counts(medal_counts.Year == year_2024, :);

% 创建比较表格
comparison_table = table(all_countries, 'VariableNames', {'NOC'});

% 添加2028年预测奖牌数
for i = 1:length(all_countries)
    noc = all_countries{i};
    idx = find(strcmp(predictions_sorted.Country, noc));
    if ~isempty(idx)
        comparison_table.Predicted_2028(i) = predictions_sorted.Predicted_Medals(idx);
    else
        comparison_table.Predicted_2028(i) = 0;
    end
end

% 添加2024年实际奖牌数
for i = 1:length(all_countries)
    noc = all_countries{i};
    idx = find(strcmp(data_2024.NOC, noc));
    if ~isempty(idx)
        comparison_table.Actual_2024(i) = data_2024.Total(idx);
    else
        comparison_table.Actual_2024(i) = 0;
    end
end

% 计算进步/退步
comparison_table.Change = comparison_table.Predicted_2028 - comparison_table.Actual_2024;
comparison_table.Percent_Change = 100 * comparison_table.Change ./ max(comparison_table.Actual_2024, 1); % 避免除0

% 按进步幅度排序（正数表示进步，负数表示退步）
progress_sorted = sortrows(comparison_table, 'Change', 'descend');
regress_sorted = sortrows(comparison_table, 'Change', 'ascend');

% 显示进步最多的10个国家
fprintf('\n=== 进步最多的国家（2028年预测 vs 2024年实际）===\n');
fprintf('排名  NOC  预测2028  实际2024  进步  进步幅度%%\n');
top_n = min(10, height(progress_sorted));
for i = 1:top_n
    fprintf('%2d   %-10s %6.1f %8.0f %6.1f %8.1f%%\n', ...
        i, progress_sorted.NOC{i}, ...
        progress_sorted.Predicted_2028(i), ...
        progress_sorted.Actual_2024(i), ...
        progress_sorted.Change(i), ...
        progress_sorted.Percent_Change(i));
end

% 显示退步最多的10个国家
fprintf('\n=== 退步最多的国家（2028年预测 vs 2024年实际）===\n');
fprintf('排名  NOC  预测2028  实际2024  退步  退步幅度%%\n');
top_n = min(10, height(regress_sorted));
for i = 1:top_n
    fprintf('%2d   %-10s %6.1f %8.0f %6.1f %8.1f%%\n', ...
        i, regress_sorted.NOC{i}, ...
        regress_sorted.Predicted_2028(i), ...
        regress_sorted.Actual_2024(i), ...
        regress_sorted.Change(i), ...
        regress_sorted.Percent_Change(i));
end

% 可视化比较
figure('Position', [100, 100, 1200, 500]);

subplot(1,2,1);
top_countries = progress_sorted.NOC(1:min(15, height(progress_sorted)));
bar_data = zeros(length(top_countries), 2);
for i = 1:length(top_countries)
    idx = find(strcmp(comparison_table.NOC, top_countries{i}));
    bar_data(i, 1) = comparison_table.Actual_2024(idx);
    bar_data(i, 2) = comparison_table.Predicted_2028(idx);
end
bar(1:length(top_countries), bar_data);
set(gca, 'XTick', 1:length(top_countries), 'XTickLabel', top_countries);
xlabel('Team');
ylabel('Number of medals');
legend('2024', '2028', 'Location', 'best');
grid on;
xtickangle(45);

subplot(1,2,2);
bottom_countries = regress_sorted.NOC(1:min(15, height(regress_sorted)));
bar_data2 = zeros(length(bottom_countries), 2);
for i = 1:length(bottom_countries)
    idx = find(strcmp(comparison_table.NOC, bottom_countries{i}));
    bar_data2(i, 1) = comparison_table.Actual_2024(idx);
    bar_data2(i, 2) = comparison_table.Predicted_2028(idx);
end
bar(1:length(bottom_countries), bar_data2);
set(gca, 'XTick', 1:length(bottom_countries), 'XTickLabel', bottom_countries);
xlabel('Team');
ylabel('Number of medals');
legend('2024', '2028', 'Location', 'best');
grid on;
xtickangle(45);

% 保存比较结果
writetable(comparison_table, '2024_2028_comparison.csv');
writetable(progress_sorted, 'top_progress_countries.csv');
writetable(regress_sorted, 'top_regress_countries.csv');

fprintf('\n比较结果已保存到文件：\n');
fprintf('1. 2024_2028_comparison.csv - 完整比较数据\n');
fprintf('2. top_progress_countries.csv - 进步最多国家\n');
fprintf('3. top_regress_countries.csv - 退步最多国家\n');

%% 13. 简化版：基于预测值判断首枚奖牌
% 找出预测奖牌数>0但历史上从未获奖的国家

% 获取历史获奖国家
historical_winners = unique(medal_counts.NOC(medal_counts.Total > 0));

% 找出潜在的首枚奖牌国家
first_medal_candidates = {};
first_medal_probabilities = [];

for i = 1:length(all_countries)
    noc = all_countries{i};
    idx = find(strcmp(predictions_sorted.Country, noc));
    
    if ~isempty(idx)
        pred_medals = predictions_sorted.Predicted_Medals(idx);
        
        % 如果该国家历史上从未获奖且预测会获奖
        if ~ismember(noc, historical_winners) && pred_medals > 0
            first_medal_candidates{end+1} = noc;
            
            % 简单概率估计
            if pred_medals > 3
                prob = 0.9;
            elseif pred_medals > 2
                prob = 0.7;
            elseif pred_medals > 1
                prob = 0.5;
            else
                prob = 0.3;
            end
            
            first_medal_probabilities(end+1) = prob;
        end
    end
end

% 显示结果
fprintf('\n=== 预测获得首枚奖牌的国家 ===\n');
fprintf('预测获得首枚奖牌的国家数量: %d\n', length(first_medal_candidates));

if ~isempty(first_medal_candidates)
    for i = 1:length(first_medal_candidates)
        idx = find(strcmp(predictions_sorted.Country, first_medal_candidates{i}));
        fprintf('%d. %s: 预测奖牌数=%.1f, 获得首枚奖牌概率≈%.0f%%\n', ...
            i, first_medal_candidates{i}, ...
            predictions_sorted.Predicted_Medals(idx), ...
            first_medal_probabilities(i)*100);
    end
end
%% 14. 输出2024年参赛但从未获奖的国家名单
fprintf('\n=== 2024年参赛但从未获奖的国家/地区名单 ===\n');

% 获取2024年参赛国家列表
participants_2024 = unique(athletes_2028.Team);

% 筛选从未获奖的国家
never_won_countries = {};
for i = 1:length(participants_2024)
    noc = participants_2024{i};
    if ~ismember(noc, historical_winners)
        never_won_countries{end+1} = noc;
    end
end

fprintf('总数: %d 个国家/地区\n', length(never_won_countries));

if ~isempty(never_won_countries)
    % 按字母顺序排序
    never_won_sorted = sort(never_won_countries);
    
    fprintf('名单如下：\n');
    col_count = 0;
    for i = 1:length(never_won_sorted)
        fprintf('%-15s', never_won_sorted{i});
        col_count = col_count + 1;
        if col_count == 4
            fprintf('\n');
            col_count = 0;
        end
    end
    if col_count > 0
        fprintf('\n');
    end
    
    % 保存到文件
    never_won_table = table(never_won_sorted', 'VariableNames', {'Country'});
    writetable(never_won_table, 'never_won_countries_2024.csv');
    fprintf('\n名单已保存到: never_won_countries_2024.csv\n');
else
    fprintf('所有2024年参赛国家/地区都曾获得过奥运奖牌\n');
end