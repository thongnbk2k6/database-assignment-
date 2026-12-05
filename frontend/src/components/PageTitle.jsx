import React from 'react';

export const PageTitle = ({ title, subtitle, extra }) => {
  return (
    <div className="page-header-container">
      <div>
        <h1 className="page-title">{title}</h1>
        {subtitle && <p className="page-subtitle">{subtitle}</p>}
      </div>
      {extra && <div>{extra}</div>}
    </div>
  );
};
