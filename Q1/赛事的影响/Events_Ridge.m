clear; clc; close all;

%% 1. 数据加载和预处理
cd('C:\Users\LCY\Desktop\学习\课余\比赛\美赛\第二次训练题\mcm2025c\2025_Problem_C_Data\2025_Problem_C_Data');
athletes = readtable('summerOly_athletes.csv');
target_country = 'China';

% 筛选中国运动员数据
chinese_athletes = athletes(strcmp(athletes.Team, target_country), :);
chinese_2020 = chinese_athletes(chinese_athletes.Year == 2020, :);
unique_events_2024 = unique(chinese_2020.Event);

%% 2. 计算Event得分
weights = [0.8^3, 0.8^2, 0.8^1];
years_to_check = [2012, 2016, 2020];

events_results = table(unique_events_2024, 'VariableNames', {'Event'});
events_results.Sport = cell(height(events_results), 1);
events_results.Total_Weighted_Score = zeros(height(events_results), 1);

for i = 1:length(unique_events_2024)
    event = unique_events_2024{i};
    
    % 获取运动类别
    event_data = chinese_2020(strcmp(chinese_2020.Event, event), :);
    if ~isempty(event_data)
        events_results.Sport{i} = event_data.Sport{1};
    else
        events_results.Sport{i} = 'Unknown';
    end
    
    % 计算加权得分
    weighted_score = 0;
    for j = 1:length(years_to_check)
        year = years_to_check(j);
        year_data = chinese_athletes(strcmp(chinese_athletes.Event, event) & chinese_athletes.Year == year, :);
        
        if ~isempty(year_data)
            score = 0;
            for k = 1:height(year_data)
                medal = year_data.Medal{k};
                if strcmp(medal, 'Gold'), score = score + 3;
                elseif strcmp(medal, 'Silver'), score = score + 2;
                elseif strcmp(medal, 'Bronze'), score = score + 1;
                end
            end
            weighted_score = weighted_score + score * weights(j);
        end
    end
    
    events_results.Total_Weighted_Score(i) = weighted_score;
end

%% 3. 按Sport汇总
unique_sports = unique(events_results.Sport);
sport_analysis = table(unique_sports, 'VariableNames', {'Sport'});
sport_analysis.Total_Score = zeros(height(sport_analysis), 1);
sport_analysis.Event_Count = zeros(height(sport_analysis), 1);

for i = 1:length(unique_sports)
    sport = unique_sports{i};
    sport_indices = strcmp(events_results.Sport, sport);
    sport_scores = events_results.Total_Weighted_Score(sport_indices);
    
    sport_analysis.Total_Score(i) = sum(sport_scores);
    sport_analysis.Event_Count(i) = sum(sport_indices);
    sport_analysis.Average_Score(i) = mean(sport_scores);
end

% 计算百分比
total_all_sports = sum(sport_analysis.Total_Score);
sport_analysis.Percentage = (sport_analysis.Total_Score / total_all_sports) * 100;
sport_analysis_sorted = sortrows(sport_analysis, 'Percentage', 'descend');

%% 4. 可视化（修正散点图错误）
figure('Position', [100, 100, 1200, 400]);

% 饼图
subplot(1,3,1);
top_n = min(8, height(sport_analysis_sorted));
if height(sport_analysis_sorted) > top_n
    top_sports = sport_analysis_sorted(1:top_n, :);
    others_percentage = 100 - sum(top_sports.Percentage);
    pie_data = [top_sports.Percentage; others_percentage];
    pie_labels = [top_sports.Sport; {'Others'}];
else
    pie_data = sport_analysis_sorted.Percentage;
    pie_labels = sport_analysis_sorted.Sport;
end
pie(pie_data);
legend(pie_labels, 'Location', 'eastoutside');
title(sprintf('%s各运动类别能力分布', target_country));

% 条形图
subplot(1,3,2);
bar_data = sport_analysis_sorted.Total_Score(1:min(10, height(sport_analysis_sorted)));
bar_labels = sport_analysis_sorted.Sport(1:min(10, height(sport_analysis_sorted)));
bar(bar_data);
set(gca, 'XTickLabel', bar_labels);
xlabel('运动类别');
ylabel('总能力得分');
title('各运动类别总能力得分（前10名）');
grid on;
xtickangle(45);

% 修正的散点图
subplot(1,3,3);
% 确保标记大小大于0
marker_sizes = sport_analysis.Percentage;
marker_sizes(marker_sizes <= 0) = 1;  % 设置最小大小为1
marker_sizes = marker_sizes * 2;  % 适当缩放

scatter(sport_analysis.Event_Count, sport_analysis.Average_Score, ...
    marker_sizes, 'filled', 'MarkerEdgeColor', 'k');
xlabel('项目数量');
ylabel('平均得分');
title('项目数量 vs 平均得分');
grid on;

% 只标注主要类别
[~, idx] = sort(sport_analysis.Percentage, 'descend');
for i = 1:min(6, height(sport_analysis))
    j = idx(i);
    text(sport_analysis.Event_Count(j)+0.1, sport_analysis.Average_Score(j), ...
        sport_analysis.Sport{j}, 'FontSize', 8);
end

%% 5. 输出结果
fprintf('\n=== %s在2024年各运动项目能力分布预测 ===\n', target_country);
for i = 1:height(sport_analysis_sorted)
    fprintf('%2d. %-20s: %6.2f%% (项目数: %2d, 平均得分: %5.2f)\n', ...
        i, sport_analysis_sorted.Sport{i}, ...
        sport_analysis_sorted.Percentage(i), ...
        sport_analysis_sorted.Event_Count(i), ...
        sport_analysis_sorted.Average_Score(i));
end

% 保存数据
writetable(events_results, sprintf('%s_event_analysis.csv', target_country));
writetable(sport_analysis_sorted, sprintf('%s_sport_analysis.csv', target_country));