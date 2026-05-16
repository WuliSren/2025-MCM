clear; clc; close all;

%% 读取数据文件
cd('C:\Users\LCY\Desktop\学习\课余\比赛\美赛\第二次训练题\mcm2025c\2025_Problem_C_Data\2025_Problem_C_Data');
athletes = readtable('summerOly_athletes.csv');
medals = readtable('summerOly_medal_counts.csv');
coaches = readtable('Great_Coach.xlsx');
programs = readtable('summerOly_programs.csv');

%% 主程序
% 1. 获取突增样本
threshold = 0.2;
surge_samples = find_surge_samples(threshold, athletes);

% 2. 获取名帅样本
coach_samples = {};
for i = 1:height(coaches)
    for year = coaches.Start(i):4:min(coaches.End(i), 2024)
        if year >= 1992
            coach_samples{end+1} = struct(...
                'Year', year, ...
                'Country', coaches.Country{i}, ...
                'Sport', coaches.Sport{i}, ...
                'CoachName', coaches.Name{i});
        end
    end
end
coach_samples = struct2table([coach_samples{:}]);

% 3. 标记突增样本中是否有名帅
surge_samples.HasCoach = false(height(surge_samples), 1);
for i = 1:height(surge_samples)
    current_country = surge_samples.Country{i};
    current_sport = surge_samples.Sport{i};
    
    match = any(strcmp(coach_samples.Country, current_country) & ...
                coach_samples.Year == surge_samples.Year(i) & ...
                strcmp(coach_samples.Sport, current_sport));
    surge_samples.HasCoach(i) = match;
end

% 4. 提取特征（删除教练效果）
features_table = table();
for i = 1:height(surge_samples)
    sample = surge_samples(i, :);
    
    % 直接使用表索引
    country_name = sample.Country;
    sport_name = sample.Sport;
    year_value = sample.Year;
    
    % 确保是字符/字符串类型
    if iscell(country_name)
        country_name = country_name{1};
    end
    if iscell(sport_name)
        sport_name = sport_name{1};
    end
    
    % 修改这里：只需要传入4个参数，不需要coaches了
    feats = getOlympicFeatures(athletes, country_name, year_value, sport_name);
    
    % 只保留三个特征：历史得分、运动员数、优势度
    feat_row = table(...
        feats.HistMedalScore, ...
        feats.AthleteCount, ...
        feats.Dominance, ...
        'VariableNames', {'HistScore', 'AthleteCount', 'Dominance'});
    
    feat_row.HasCoach = sample.HasCoach;
    
    features_table = [features_table; feat_row];
end

% 5. 随机森林分类（改为3个特征）
X = table2array(features_table(:, 1:3)); % 改为1:3
Y = features_table.HasCoach;

% 平衡数据检查
fprintf('原始样本分布：\n');
fprintf('  名帅组：%d 个样本\n', sum(Y));
fprintf('  非名帅组：%d 个样本\n', sum(~Y));

%% ====== 新增：欠采样处理 ======
fprintf('\n=== 进行欠采样处理 ===\n');

% 设置随机种子保证可重复性
rng(42);

% 分离两组样本
minority_idx = find(Y == 1);  % 名帅组（少数类）
majority_idx = find(Y == 0);  % 非名帅组（多数类）

% 计算需要抽样的数量
% 如果名帅组少于10个，保持原样；如果多于10个，抽取10个
if length(minority_idx) < 10
    target_minority = length(minority_idx);
else
    target_minority = 10;
end

% 从多数类中随机抽取相同数量的样本
target_majority = target_minority;

% 随机抽取样本
if target_minority < length(minority_idx)
    minority_selected = minority_idx(randperm(length(minority_idx), target_minority));
else
    minority_selected = minority_idx;
end

if target_majority < length(majority_idx)
    majority_selected = majority_idx(randperm(length(majority_idx), target_majority));
else
    majority_selected = majority_idx;
end

% 合并抽样后的数据
balanced_idx = [minority_selected; majority_selected];
X_balanced = X(balanced_idx, :);
Y_balanced = Y(balanced_idx);

% 更新X和Y
X = X_balanced;
Y = Y_balanced;

fprintf('平衡后样本分布：\n');
fprintf('  名帅组：%d 个样本\n', sum(Y));
fprintf('  非名帅组：%d 个样本\n', sum(~Y));

%% ====== 继续原有分析 ======
if sum(Y) < 5 || sum(~Y) < 5
    warning('样本数量不足，可能影响模型效果！');
end

rng(42); % 重置随机种子
RF = fitcensemble(X, Y, 'Method', 'Bag', 'NumLearningCycles', 100);
imp = predictorImportance(RF);

% 6. 输出特征重要性
fprintf('\n=== 特征重要性排序 ===\n');
feature_names = {'Historical scores', 'Number of athletes', 'dominance degree'}; % 删除教练效果
[~, idx] = sort(imp, 'descend');
for i = 1:3 % 改为3
    fprintf('%d. %s: %.4f\n', i, feature_names{idx(i)}, imp(idx(i)));
end

% 7. PSM匹配（使用平衡后的数据）
[~, ps] = pscore(X, Y);
treated = find(Y == 1);
control = find(Y == 0);

if isempty(treated) || isempty(control)
    error('没有足够的样本进行PSM匹配！');
end

matched_pairs = [];
control_indices = control; % 保存原始索引
temp_ps = ps(control); % 保存对照组的倾向得分

for i = 1:length(treated)
    [~, match_idx] = min(abs(temp_ps - ps(treated(i))));
    matched_pairs = [matched_pairs; treated(i), control_indices(match_idx)];
    control_indices(match_idx) = [];
    temp_ps(match_idx) = [];
end

% 8. 特征比较
fprintf('\n=== 特征比较（名帅组 vs 对照组）===\n');
fprintf('%-12s %-10s %-10s %-10s %-10s\n', '特征', '名帅组', '对照组', '差值', 'p值');
for f = 1:3 % 改为3
    treated_vals = X(matched_pairs(:,1), f);
    control_vals = X(matched_pairs(:,2), f);
    treated_mean = mean(treated_vals);
    control_mean = mean(control_vals);
    
    if length(treated_vals) > 1 && length(control_vals) > 1
        [~, p_val] = ttest2(treated_vals, control_vals);
    else
        p_val = NaN;
    end
    
    fprintf('%-12s %-10.2f %-10.2f %-10.2f %-10.4f%s\n', ...
        feature_names{f}, treated_mean, control_mean, ...
        treated_mean - control_mean, p_val, ternary(p_val < 0.05, '*', ''));
end

% 9. 可视化
figure('Position', [100,100,1200,500]);

% 特征重要性
subplot(1,3,1);
barh(imp(end:-1:1));
set(gca, 'YTick', 1:3, 'YTickLabel', feature_names(end:-1:1)); % 改为3
xlabel('Importance score');

% 特征分布对比
subplot(1,3,2);
hold on;
boxplot_data = [];
group_labels = [];
for f = 1:3 % 改为3
    boxplot_data = [boxplot_data; X(Y==1, f); X(Y==0, f)];
    group_labels = [group_labels; ...
                    repmat({sprintf('%s-Famous coach', feature_names{f})}, sum(Y), 1); ...
                    repmat({sprintf('%s-Comparison', feature_names{f})}, sum(~Y), 1)];
end
if ~isempty(boxplot_data)
    boxplot(boxplot_data, group_labels, 'Colors', repmat([0 0 1; 1 0 0], 3, 1)); % 改为3
    ylabel('eigenvalue');
    xtickangle(45);
    grid on;
else
    text(0.5, 0.5, '无足够数据绘制箱线图', 'HorizontalAlignment', 'center');
end

% 倾向得分分布
subplot(1,3,3);
hold on;
if ~isempty(ps(Y==1))
    histogram(ps(Y==1), 'FaceColor', 'b', 'FaceAlpha', 0.5, 'BinWidth', 0.05);
end
if ~isempty(ps(Y==0))
    histogram(ps(Y==0), 'FaceColor', 'r', 'FaceAlpha', 0.5, 'BinWidth', 0.05);
end
xlabel('propensity score');
ylabel('frequency');
legend('Famous coach group', 'Control group');
grid on;

% 10. 输出结果
fprintf('\n=== 与名帅效应强相关的特征组合 ===\n');
top_features = feature_names(idx(1:2));
fprintf('1. %s + %s\n', top_features{1}, top_features{2});

fprintf('\n=== 名帅效应典型模式 ===\n');
for f = 1:2
    top_idx = idx(f);
    treated_mean = mean(X(Y==1, top_idx));
    control_mean = mean(X(Y==0, top_idx));
    
    if treated_mean > control_mean
        pattern = '较高';
    else
        pattern = '较低';
    end
    
    fprintf('名帅组通常具有%s的%s\n', pattern, feature_names{top_idx});
end

%% 辅助函数
function [beta, ps] = pscore(X, Y)
    beta = glmfit(X, Y, 'binomial');
    ps = 1./(1+exp([ones(size(X,1),1), X] * beta));
end

function result = ternary(condition, true_val, false_val)
    if condition
        result = true_val;
    else
        result = false_val;
    end
end

%% 特征提取函数（删除教练效果和coaches参数）
function features = getOlympicFeatures(athletes, country, year, sport)  % 移除coaches参数
    features = struct();
    features.Country = country;
    features.Year = year;
    features.Sport = sport;
    
    %% 1. 历史奖牌得分
    past_years = year - [4, 8, 12];
    time_weights = [0.8^3, 0.8^2, 0.8^1];
    
    hist_score = 0;
    for i = 1:3
        y = past_years(i);
        idx = athletes.Year == y & strcmp(athletes.Team, country) & ...
               strcmp(athletes.Sport, sport) & ~strcmp(athletes.Medal, 'No medal');
        
        if any(idx)
            data = athletes(idx, :);
            for j = 1:height(data)
                switch data.Medal{j}
                    case 'Gold', hist_score = hist_score + 3 * time_weights(i);
                    case 'Silver', hist_score = hist_score + 2 * time_weights(i);
                    case 'Bronze', hist_score = hist_score + 1 * time_weights(i);
                end
            end
        end
    end
    features.HistMedalScore = hist_score;
    
    %% 2. 运动员数量
    idx = athletes.Year == year & strcmp(athletes.Team, country) & ...
          strcmp(athletes.Sport, sport);
    features.AthleteCount = sum(idx);
    
    %% 3. 优势项目占比
    sport_idx = athletes.Year >= past_years(3) & strcmp(athletes.Team, country) & ...
                strcmp(athletes.Sport, sport) & ~strcmp(athletes.Medal, 'No medal');
    
    sport_total = 0;
    if any(sport_idx)
        data = athletes(sport_idx, :);
        for j = 1:height(data)
            switch data.Medal{j}
                case 'Gold', sport_total = sport_total + 3;
                case 'Silver', sport_total = sport_total + 2;
                case 'Bronze', sport_total = sport_total + 1;
            end
        end
    end
    
    all_idx = athletes.Year >= past_years(3) & strcmp(athletes.Team, country) & ...
              ~strcmp(athletes.Medal, 'No medal');
    
    all_total = 0;
    if any(all_idx)
        data = athletes(all_idx, :);
        for j = 1:height(data)
            switch data.Medal{j}
                case 'Gold', all_total = all_total + 3;
                case 'Silver', all_total = all_total + 2;
                case 'Bronze', all_total = all_total + 1;
            end
        end
    end
    
    features.Dominance = sport_total / max(all_total, 1) * 100;
    
end

%% 突增样本检测函数
function surge_samples = find_surge_samples(threshold, athletes)
    years = 1992:4:2024;
    countries = {'China', 'United States', 'Japan'};
    sports = unique(athletes.Sport);
    
    surge_samples = {};
    
    for c = 1:length(countries)
        for s = 1:length(sports)
            country = countries{c};
            sport = sports{s};
            
            scores = zeros(length(years), 1);
            for y_idx = 1:length(years)
                year = years(y_idx);
                idx = athletes.Year == year & strcmp(athletes.Team, country) & ...
                      strcmp(athletes.Sport, sport) & ~strcmp(athletes.Medal, 'No medal');
                
                if any(idx)
                    data = athletes(idx, :);
                    for m = 1:height(data)
                        switch data.Medal{m}
                            case 'Gold', scores(y_idx) = scores(y_idx) + 3;
                            case 'Silver', scores(y_idx) = scores(y_idx) + 2;
                            case 'Bronze', scores(y_idx) = scores(y_idx) + 1;
                        end
                    end
                end
            end
            
            for y_idx = 2:length(years)
                if scores(y_idx-1) > 0
                    growth = (scores(y_idx) - scores(y_idx-1)) / scores(y_idx-1);
                    if growth > threshold
                        surge_samples{end+1} = struct(...
                            'Year', years(y_idx), ...
                            'Country', country, ...
                            'Sport', sport, ...
                            'Score', scores(y_idx), ...
                            'PrevScore', scores(y_idx-1), ...
                            'Growth', growth*100);
                    end
                end
            end
        end
    end
    
    surge_samples = struct2table([surge_samples{:}]);
end